-- =============================================================================
-- Setup 75 - Federated governance: the enterprise standards library
-- =============================================================================
-- The governance team (WS_DATA_GOVERNOR) publishes standards once; every domain uses
-- them on its own products. The governor never owns or changes a domain's data.
--
--   WS_GOVERNANCE_DB.STANDARDS.KEY_DATES          business key dates (like an SAP key date)
--   WS_GOVERNANCE_DB.STANDARDS.PAST_DUE_COUNT     custom data metric function (quality check)
--   WS_GOVERNANCE_DB.STANDARDS.<DOMAIN>_DATA_TEAM contacts shown in Horizon Catalog
--   WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS     the contract registry
--   WS_GOVERNANCE_DB.STANDARDS.REGISTER_CONTRACT  validates a contract file and registers it
--   WS_GOVERNANCE_DB.STANDARDS.CHECK_PRODUCT      compares a live product with its contract
--
-- Snowflake terms:
--   Data metric function (DMF) - a function that measures one aspect of data quality, such as
--     the number of NULLs in a column. Snowflake ships system DMFs (SNOWFLAKE.CORE.*);
--     custom DMFs are written in SQL.
--   Expectation - a condition on a DMF result, for example VALUE = 0, that must hold.
--   Contact - a named person or team attached to an object and shown in Horizon Catalog.
-- Safe to run again.
-- =============================================================================

-- ---------- Account-level grants (ACCOUNTADMIN) --------------------------------
USE ROLE ACCOUNTADMIN;

-- Domain owners may run quality checks on their own products and see the results.
GRANT EXECUTE DATA METRIC FUNCTION ON ACCOUNT TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT EXECUTE DATA METRIC FUNCTION ON ACCOUNT TO ROLE WS_RISK_PROVIDER;
GRANT EXECUTE DATA METRIC FUNCTION ON ACCOUNT TO ROLE WS_FINANCE_CONSUMER;
GRANT DATABASE ROLE SNOWFLAKE.DATA_METRIC_USER TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT DATABASE ROLE SNOWFLAKE.DATA_METRIC_USER TO ROLE WS_RISK_PROVIDER;
GRANT DATABASE ROLE SNOWFLAKE.DATA_METRIC_USER TO ROLE WS_FINANCE_CONSUMER;
GRANT APPLICATION ROLE SNOWFLAKE.DATA_QUALITY_MONITORING_VIEWER TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT APPLICATION ROLE SNOWFLAKE.DATA_QUALITY_MONITORING_VIEWER TO ROLE WS_RISK_PROVIDER;
GRANT APPLICATION ROLE SNOWFLAKE.DATA_QUALITY_MONITORING_VIEWER TO ROLE WS_FINANCE_CONSUMER;
GRANT APPLICATION ROLE SNOWFLAKE.DATA_QUALITY_MONITORING_VIEWER TO ROLE WS_DATA_GOVERNOR;

-- The governor reads contract files from the workshop repository.
GRANT USAGE ON DATABASE WS_DM_KIT TO ROLE WS_DATA_GOVERNOR;
GRANT USAGE ON SCHEMA WS_DM_KIT.PUBLIC TO ROLE WS_DATA_GOVERNOR;
GRANT READ ON GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS TO ROLE WS_DATA_GOVERNOR;

-- ---------- The standards library (WS_DATA_GOVERNOR) ---------------------------
USE ROLE WS_DATA_GOVERNOR;
USE WAREHOUSE WS_DM_WH;
USE SCHEMA WS_GOVERNANCE_DB.STANDARDS;

-- Business key dates. A quality check may not call CURRENT_DATE (its result must not
-- depend on when it runs), so checks compare against a key date the governor sets,
-- like the key date of an SAP report. Setup sets it to the day you run the setup.
CREATE TABLE IF NOT EXISTS KEY_DATES (
    KEY_DATE_NAME VARCHAR NOT NULL,
    KEY_DATE      DATE    NOT NULL,
    DESCRIPTION   VARCHAR,
    PRIMARY KEY (KEY_DATE_NAME)
) COMMENT = 'Business key dates used by quality checks, maintained by governance';

MERGE INTO KEY_DATES t
USING (SELECT 'QUALITY_KEY_DATE' AS KEY_DATE_NAME, CURRENT_DATE() AS KEY_DATE,
              'Reference date for date-based quality checks' AS DESCRIPTION) s
ON t.KEY_DATE_NAME = s.KEY_DATE_NAME
WHEN MATCHED THEN UPDATE SET KEY_DATE = s.KEY_DATE
WHEN NOT MATCHED THEN INSERT (KEY_DATE_NAME, KEY_DATE, DESCRIPTION) VALUES (s.KEY_DATE_NAME, s.KEY_DATE, s.DESCRIPTION);

-- Custom quality check: how many dates in a column lie before the quality key date?
-- On open purchase orders, these are deliveries that are overdue.
-- IF NOT EXISTS, not OR REPLACE: replacing a data metric function detaches it from every
-- table that uses it, which would silently remove the checks you attach in Lab 1.
CREATE DATA METRIC FUNCTION IF NOT EXISTS PAST_DUE_COUNT(ARG_T TABLE(ARG_D DATE))
    RETURNS NUMBER
    COMMENT = 'Enterprise standard: number of dates before the QUALITY_KEY_DATE (e.g. overdue open orders)'
AS
'SELECT COUNT_IF(ARG_D < (SELECT KEY_DATE FROM WS_GOVERNANCE_DB.STANDARDS.KEY_DATES WHERE KEY_DATE_NAME = ''QUALITY_KEY_DATE'')) FROM ARG_T';

-- Contacts: who to ask about a domain's products. Shown in Horizon Catalog.
CREATE CONTACT IF NOT EXISTS PROCUREMENT_DATA_TEAM
    EMAIL_DISTRIBUTION_LIST = 'procurement-data@example.com'
    COMMENT = 'Procurement data team (fictitious address)';
CREATE CONTACT IF NOT EXISTS RISK_DATA_TEAM
    EMAIL_DISTRIBUTION_LIST = 'risk-data@example.com'
    COMMENT = 'Supply Chain Risk data team (fictitious address)';
CREATE CONTACT IF NOT EXISTS FINANCE_DATA_TEAM
    EMAIL_DISTRIBUTION_LIST = 'finance-data@example.com'
    COMMENT = 'Finance data team (fictitious address)';

-- The contract registry: one row per data product, filled by REGISTER_CONTRACT.
CREATE TABLE IF NOT EXISTS DATA_CONTRACTS (
    PRODUCT_NAME      VARCHAR NOT NULL,
    PRODUCT_VERSION   VARCHAR,
    STATUS            VARCHAR,
    OBJECT_NAME       VARCHAR,
    DOMAIN            VARCHAR,
    OWNER_ROLE        VARCHAR,
    PRODUCT_OWNER     VARCHAR,
    BUSINESS_PURPOSE  VARCHAR,
    GRAIN             VARCHAR,
    TARGET_LAG        VARCHAR,
    CONTRACT          VARIANT,
    CONTRACT_FILE     VARCHAR,
    REGISTERED_BY     VARCHAR,
    REGISTERED_AT     TIMESTAMP_LTZ,
    PRIMARY KEY (PRODUCT_NAME)
) COMMENT = 'Contract registry: the registered data contract of every data product';

-- Reads a whole file as one value (used to read contract YAML files).
CREATE FILE FORMAT IF NOT EXISTS WHOLE_FILE
    TYPE = CSV FIELD_DELIMITER = NONE RECORD_DELIMITER = NONE
    FIELD_OPTIONALLY_ENCLOSED_BY = NONE ESCAPE_UNENCLOSED_FIELD = NONE SKIP_HEADER = 0;

-- REGISTER_CONTRACT('contracts/<file>.yaml' [, DRY_RUN])
-- Validates the contract against the template; if valid and not a dry run, stores it.
CREATE OR REPLACE PROCEDURE REGISTER_CONTRACT(CONTRACT_FILE VARCHAR, DRY_RUN BOOLEAN DEFAULT FALSE)
    RETURNS TABLE (CHECK_NO VARCHAR, CHECK_NAME VARCHAR, RESULT VARCHAR, DETAIL VARCHAR)
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    PACKAGES = ('snowflake-snowpark-python', 'pyyaml')
    HANDLER = 'run'
    COMMENT = 'Governance: validate a data contract file against the template and register it'
    EXECUTE AS OWNER
AS
$$
import re, json, yaml

DOMAINS = {'PROCUREMENT', 'RISK', 'FINANCE', 'GOVERNANCE'}
STATUSES = {'draft', 'published', 'deprecated', 'planned'}
SEVERITIES = {'blocking', 'warning'}

def g(d, path):
    cur = d
    for p in path.split('.'):
        if not isinstance(cur, dict) or p not in cur:
            return None
        cur = cur[p]
    return cur

def blank(v):
    return v is None or (isinstance(v, str) and v.strip() == '') or (isinstance(v, (list, dict)) and len(v) == 0)

def run(session, contract_file, dry_run):
    rows = []
    def add(no, name, ok, detail=''):
        rows.append((no, name, 'PASS' if ok else 'FAIL', detail))

    if not re.fullmatch(r'contracts/[a-z0-9_]+\.yaml', contract_file or ''):
        add('0', 'File name', False, "Use the form 'contracts/<file>.yaml' (lowercase)")
        return session.create_dataframe(rows, schema=['CHECK_NO', 'CHECK_NAME', 'RESULT', 'DETAIL'])
    try:
        text = session.sql(
            "SELECT $1 FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/" + contract_file
            + " (FILE_FORMAT => 'WS_GOVERNANCE_DB.STANDARDS.WHOLE_FILE')").collect()[0][0]
        c = yaml.safe_load(text)
        add('0', 'File read and parsed', isinstance(c, dict), contract_file)
    except Exception as e:
        add('0', 'File read and parsed', False, str(e)[:200])
        return session.create_dataframe(rows, schema=['CHECK_NO', 'CHECK_NAME', 'RESULT', 'DETAIL'])

    name = g(c, 'product.name') or ''
    ver = str(g(c, 'product.version') or '')
    obj = g(c, 'product.object') or ''
    m = re.fullmatch(r'DP_[A-Z0-9_]+_V(\d+)', name)
    vm = re.fullmatch(r'(\d+)\.(\d+)\.(\d+)', ver)
    probs = []
    if g(c, 'contract_standard') != 'WS_DM_CONTRACT_V1': probs.append('contract_standard must be WS_DM_CONTRACT_V1')
    if not m: probs.append('product.name must look like DP_<NAME>_V<n>')
    if not vm: probs.append('product.version must look like 1.0.0')
    if m and vm and m.group(1) != vm.group(1): probs.append('major version in the name and product.version differ')
    if g(c, 'product.status') not in STATUSES: probs.append('product.status must be one of ' + ', '.join(sorted(STATUSES)))
    if not re.fullmatch(r'[A-Z0-9_]+\.[A-Z0-9_]+\.' + re.escape(name), obj or ''): probs.append('product.object must be <DB>.<SCHEMA>.' + name)
    if blank(g(c, 'product.object_type')): probs.append('product.object_type is missing')
    add('P', 'Product identity', not probs, '; '.join(probs) or name + ' ' + ver)

    add('1', 'Business purpose', not blank(g(c, 'business_purpose')), '' if not blank(g(c, 'business_purpose')) else 'business_purpose is missing')

    probs = []
    if g(c, 'ownership.domain') not in DOMAINS: probs.append('ownership.domain must be one of ' + ', '.join(sorted(DOMAINS)))
    if blank(g(c, 'ownership.owner_role')): probs.append('ownership.owner_role is missing')
    if blank(g(c, 'ownership.product_owner')): probs.append('ownership.product_owner is missing')
    add('2', 'Ownership', not probs, '; '.join(probs))

    sem = g(c, 'semantics')
    ok = isinstance(sem, dict) and not (blank(sem.get('business_terms')) and blank(sem.get('measures')))
    add('3', 'Semantics', ok, '' if ok else 'semantics needs business_terms or measures')

    probs = []
    if blank(g(c, 'granularity.grain')): probs.append('granularity.grain is missing')
    pk = g(c, 'granularity.primary_key')
    if blank(pk) or not isinstance(pk, list): probs.append('granularity.primary_key must be a non-empty list')
    add('4', 'Granularity', not probs, '; '.join(probs))

    probs = []
    if blank(g(c, 'quality.schedule')): probs.append('quality.schedule is missing')
    checks = g(c, 'quality.checks')
    if blank(checks) or not isinstance(checks, list):
        probs.append('quality.checks needs at least one check')
    else:
        for i, ch in enumerate(checks, 1):
            for f in ('name', 'metric', 'expectation', 'severity'):
                if not isinstance(ch, dict) or blank(ch.get(f)): probs.append('check %d: %s is missing' % (i, f))
            if isinstance(ch, dict) and ch.get('severity') not in SEVERITIES: probs.append('check %d: severity must be blocking or warning' % i)
    add('5', 'Quality', not probs, '; '.join(probs) or '%d checks' % len(checks))

    add('6', 'Freshness', not blank(g(c, 'freshness.target_lag')), '' if not blank(g(c, 'freshness.target_lag')) else 'freshness.target_lag is missing')

    probs = [f for f in ('discoverable_by', 'access', 'approval') if blank(g(c, 'governance.' + f))]
    add('7', 'Governance', not probs, '; '.join('governance.%s is missing' % f for f in probs))

    probs = []
    cols = g(c, 'consumption.columns')
    if blank(cols) or not isinstance(cols, list):
        probs.append('consumption.columns needs at least one column')
    else:
        names = set()
        for i, col in enumerate(cols, 1):
            for f in ('name', 'type', 'description'):
                if not isinstance(col, dict) or blank(col.get(f)): probs.append('column %d: %s is missing' % (i, f))
            if isinstance(col, dict) and col.get('name'): names.add(col['name'])
        if isinstance(pk, list):
            for k in pk:
                if k not in names: probs.append('primary key %s is not in consumption.columns' % k)
    add('8', 'Consumption', not probs, '; '.join(probs) or '%d columns' % len(cols))

    valid = all(r[2] == 'PASS' for r in rows)
    if valid and not dry_run:
        session.sql("""
            MERGE INTO WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS t
            USING (SELECT ? AS PRODUCT_NAME, ? AS PRODUCT_VERSION, ? AS STATUS, ? AS OBJECT_NAME, ? AS DOMAIN,
                          ? AS OWNER_ROLE, ? AS PRODUCT_OWNER, ? AS BUSINESS_PURPOSE, ? AS GRAIN, ? AS TARGET_LAG,
                          PARSE_JSON(?) AS CONTRACT, ? AS CONTRACT_FILE) s
            ON t.PRODUCT_NAME = s.PRODUCT_NAME
            WHEN MATCHED THEN UPDATE SET PRODUCT_VERSION = s.PRODUCT_VERSION, STATUS = s.STATUS, OBJECT_NAME = s.OBJECT_NAME,
                 DOMAIN = s.DOMAIN, OWNER_ROLE = s.OWNER_ROLE, PRODUCT_OWNER = s.PRODUCT_OWNER,
                 BUSINESS_PURPOSE = s.BUSINESS_PURPOSE, GRAIN = s.GRAIN, TARGET_LAG = s.TARGET_LAG,
                 CONTRACT = s.CONTRACT, CONTRACT_FILE = s.CONTRACT_FILE,
                 REGISTERED_BY = CURRENT_USER(), REGISTERED_AT = CURRENT_TIMESTAMP()
            WHEN NOT MATCHED THEN INSERT (PRODUCT_NAME, PRODUCT_VERSION, STATUS, OBJECT_NAME, DOMAIN, OWNER_ROLE,
                 PRODUCT_OWNER, BUSINESS_PURPOSE, GRAIN, TARGET_LAG, CONTRACT, CONTRACT_FILE, REGISTERED_BY, REGISTERED_AT)
            VALUES (s.PRODUCT_NAME, s.PRODUCT_VERSION, s.STATUS, s.OBJECT_NAME, s.DOMAIN, s.OWNER_ROLE,
                 s.PRODUCT_OWNER, s.BUSINESS_PURPOSE, s.GRAIN, s.TARGET_LAG, s.CONTRACT, s.CONTRACT_FILE,
                 CURRENT_USER(), CURRENT_TIMESTAMP())""",
            params=[name, ver, g(c, 'product.status'), obj, g(c, 'ownership.domain'), g(c, 'ownership.owner_role'),
                    g(c, 'ownership.product_owner'), ' '.join(str(g(c, 'business_purpose')).split()),
                    g(c, 'granularity.grain'), str(g(c, 'freshness.target_lag')),
                    json.dumps(c, default=str), contract_file]).collect()
        rows.append(('R', 'Registered', 'PASS', name + ' ' + ver + ' stored in WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS'))
    elif valid:
        rows.append(('R', 'Registered', 'PASS', 'Valid. Dry run: not stored'))
    else:
        rows.append(('R', 'Registered', 'FAIL', 'Not stored. Fix the FAIL rows in the contract file first'))
    return session.create_dataframe(rows, schema=['CHECK_NO', 'CHECK_NAME', 'RESULT', 'DETAIL'])
$$;

-- CHECK_PRODUCT('<product name>')
-- Runs with the CALLER's privileges, so the product owner sees their own object.
-- Compares the live object with its registered contract.
CREATE OR REPLACE PROCEDURE CHECK_PRODUCT(PRODUCT_NAME VARCHAR)
    RETURNS TABLE (CHECK_NO VARCHAR, CHECK_NAME VARCHAR, EXPECTED VARCHAR, ACTUAL VARCHAR, RESULT VARCHAR)
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    PACKAGES = ('snowflake-snowpark-python')
    HANDLER = 'run'
    COMMENT = 'Governance: compare a live data product with its registered contract'
    EXECUTE AS CALLER
AS
$$
import json

def q(session, sql, params=None):
    return session.sql(sql, params=params).collect() if params else session.sql(sql).collect()

def norm(s):
    return ' '.join(str(s or '').split())

def run(session, product_name):
    rows = []
    def add(no, name, exp, act, result):
        rows.append((no, name, str(exp)[:200], str(act)[:200], result))
    def done():
        return session.create_dataframe(rows, schema=['CHECK_NO', 'CHECK_NAME', 'EXPECTED', 'ACTUAL', 'RESULT'])

    reg = q(session, "SELECT CONTRACT, STATUS FROM WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS WHERE PRODUCT_NAME = ?", [product_name])
    if not reg:
        add('C1', 'Contract registered', 'registered', 'not registered', 'FAIL')
        return done()
    c = json.loads(reg[0][0])
    add('C1', 'Contract registered', 'registered', 'version ' + str(c['product']['version']) + ', status ' + reg[0][1], 'PASS')
    db, sch, obj = c['product']['object'].split('.')
    fq = c['product']['object']

    try:
        dt = q(session, "SHOW DYNAMIC TABLES LIKE '%s' IN SCHEMA %s.%s" % (obj, db, sch))
    except Exception:
        dt = []
    if not dt:
        add('C2', 'Object exists and you can see it', fq, 'not found or no access', 'FAIL')
        return done()
    d = dt[0].as_dict()
    add('C2', 'Object exists and you can see it', fq, d.get('name'), 'PASS')

    exp_purpose = norm(c.get('business_purpose'))
    act_purpose = norm(d.get('comment'))
    add('C3', 'Table comment = business purpose', exp_purpose[:60] + '...', (act_purpose[:60] + '...') if act_purpose else '(none)',
        'PASS' if act_purpose == exp_purpose else 'FAIL')

    cols = q(session, "SELECT COLUMN_NAME, COMMENT FROM %s.INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ?" % db, [sch, obj])
    live = {r[0]: norm(r[1]) for r in cols}
    want = {col['name']: norm(col['description']) for col in c['consumption']['columns']}
    same_set = set(live) == set(want)
    add('C4', 'Columns match the contract', '%d columns' % len(want),
        '%d columns' % len(live) + ('' if same_set else '; differ: ' + ', '.join(sorted(set(live) ^ set(want)))),
        'PASS' if same_set else 'FAIL')
    good = sum(1 for k, v in want.items() if live.get(k) == v)
    add('C5', 'Column comments = contract descriptions', '%d of %d' % (len(want), len(want)), '%d of %d' % (good, len(want)),
        'PASS' if good == len(want) else 'FAIL')

    tags = {}
    try:
        for r in q(session, "SELECT TAG_NAME, TAG_VALUE, LEVEL FROM TABLE(%s.INFORMATION_SCHEMA.TAG_REFERENCES('%s', 'TABLE'))" % (db, fq)):
            if r[2] == 'TABLE':
                tags[r[0]] = r[1]
    except Exception:
        pass
    exp_tags = 'DOMAIN=%s, DATA_OWNER=%s' % (c['ownership']['domain'], c['ownership']['owner_role'])
    act_tags = 'DOMAIN=%s, DATA_OWNER=%s' % (tags.get('DOMAIN', '-'), tags.get('DATA_OWNER', '-'))
    add('C6', 'Ownership tags on the product', exp_tags, act_tags, 'PASS' if exp_tags == act_tags else 'FAIL')

    exp_lag = norm(c['freshness']['target_lag']).upper()
    act_lag = norm(d.get('target_lag')).upper()
    add('C7', 'Freshness: target lag', exp_lag, act_lag, 'PASS' if exp_lag == act_lag else 'FAIL')

    try:
        sched = q(session, "SHOW PARAMETERS LIKE 'DATA_METRIC_SCHEDULE' IN TABLE %s" % fq)
        act_sched = sched[0]['value'] if sched else ''
    except Exception:
        act_sched = '(unknown)'
    exp_sched = c['quality']['schedule']
    add('C8', 'Quality schedule', exp_sched, act_sched or '(not set)', 'PASS' if norm(act_sched).upper() == norm(exp_sched).upper() else 'FAIL')

    try:
        ev = q(session, "SELECT EXPECTATION_NAME, VALUE, EXPECTATION_VIOLATED FROM TABLE(SYSTEM$EVALUATE_DATA_QUALITY_EXPECTATIONS(REF_ENTITY_NAME => ?))", [fq])
    except Exception:
        ev = []
    # EXPECTATION_VIOLATED can come back as text ('TRUE'/'FALSE'), so compare as text.
    got = {r[0]: (r[1], str(r[2]).strip().upper() == 'TRUE') for r in ev}
    for i, ch in enumerate(c['quality']['checks'], 1):
        nm = ch['name']
        if nm not in got:
            add('Q%d' % i, 'Check ' + nm, ch['expectation'], 'not attached', 'FAIL')
            continue
        val, violated = got[nm]
        if not violated:
            res = 'PASS'
        else:
            res = 'FAIL' if ch['severity'] == 'blocking' else 'WARN'
        add('Q%d' % i, 'Check ' + nm + ' (' + ch['severity'] + ')', ch['expectation'], 'VALUE = %s' % val, res)
    return done()
$$;

-- LISTING_MANIFEST('<product name>', ['ROLE', ...], <request approval?>)
-- The enterprise listing standard: builds the organisational listing manifest (YAML) for a
-- product from its registered contract, so listing text is never retyped.
--   ACCESS_ROLES      roles in this account that get access without asking (may be empty)
--   REQUEST_APPROVAL  TRUE: everyone can discover the product and request access, and the
--                     owner approves requests in Snowsight
--   EXISTING_MANIFEST optional: the listing's current manifest. Access the owner has already
--                     granted (for example by approving a request in Snowsight) is kept, so
--                     re-publishing a listing never takes access away.
DROP PROCEDURE IF EXISTS LISTING_MANIFEST(VARCHAR, ARRAY, BOOLEAN);   -- earlier 3-argument version
CREATE OR REPLACE PROCEDURE LISTING_MANIFEST(PRODUCT_NAME VARCHAR, ACCESS_ROLES ARRAY, REQUEST_APPROVAL BOOLEAN,
                                             EXISTING_MANIFEST VARCHAR DEFAULT NULL)
    RETURNS VARCHAR
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    PACKAGES = ('snowflake-snowpark-python', 'pyyaml')
    HANDLER = 'run'
    COMMENT = 'Governance: build an organisational listing manifest from a registered contract'
    EXECUTE AS OWNER
AS
$$
import json, re, yaml

REPO = 'https://github.com/alphathia/datamesh_ws_content/blob/main/'

def run(session, product_name, access_roles, request_approval, existing_manifest=None):
    rows = session.sql("SELECT CONTRACT, CONTRACT_FILE FROM WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS WHERE PRODUCT_NAME = ?",
                       params=[product_name]).collect()
    if not rows:
        raise ValueError('Contract for %s is not registered. Run REGISTER_CONTRACT first.' % product_name)
    c = json.loads(rows[0][0]); contract_file = rows[0][1]
    p = c['product']; db, sch, obj = p['object'].split('.')
    account, region = session.sql("SELECT CURRENT_ACCOUNT_NAME(), CURRENT_REGION()").collect()[0]
    region = region.split('.')[-1]
    address = '"ORGDATACLOUD$INTERNAL$%s"' % p['name']

    def email(text):
        m = re.search(r'[\w.+-]+@[\w-]+\.[\w.]+', str(text or ''))
        return m.group(0) if m else 'data-team@example.com'

    checks = '\n'.join('- %s (%s): %s %s' % (q['name'], q['severity'], q['metric'].split('.')[-1], q['expectation'])
                       for q in c['quality']['checks'])
    terms = '\n'.join('- **%s**: %s' % (t['term'], t['definition']) for t in (c['semantics'].get('business_terms') or []))
    description = '\n'.join([
        ' '.join(str(c['business_purpose']).split()),
        '',
        '**Owner:** %s (%s, role `%s`)' % (c['ownership']['product_owner'], c['ownership']['domain'], c['ownership']['owner_role']),
        '**Grain:** %s Key: %s.' % (c['granularity']['grain'], ', '.join(c['granularity']['primary_key'])),
        '**Freshness:** within %s. %s' % (c['freshness']['target_lag'], c['freshness'].get('source_refresh', '')),
        '**Version:** %s' % p['version'],
        '',
        '**Business terms**', terms,
        '',
        '**Quality checks** (measured by the owner)', checks,
        '',
        '**How to query:** `SELECT * FROM %s.%s.%s`' % (address, sch, obj),
        '',
        '**Usage rights:** %s' % c['governance'].get('usage_rights', ''),
        '',
        'Full data contract: %s%s' % (REPO, contract_file),
    ])
    example = c['consumption'].get('example_query') or 'SELECT * FROM %s.%s.%s LIMIT 10;' % (db, sch, obj)
    example = example.replace('%s.%s.' % (db, sch), '%s.%s.' % (address, sch)).strip()

    targets = {'discovery': [{'all_internal_accounts': True}]}
    roles = [str(r) for r in (access_roles or [])]
    access = [{'account': account, 'roles': roles}] if roles else []
    # Keep access the owner has already granted (approved requests are written into the manifest).
    if existing_manifest:
        old = (yaml.safe_load(existing_manifest) or {}).get('organization_targets') or {}
        for t in (old.get('access') or []):
            same = [a for a in access if str(a.get('account')) == str(t.get('account')) and 'roles' in a and 'roles' in t]
            if same:
                same[0]['roles'] += [str(r) for r in t['roles'] if str(r) not in same[0]['roles']]
            elif t not in access:
                access.append(t)
    if access:
        targets['access'] = access
    m = {
        'title': p.get('title') or p['name'],
        'description': description,
        'resources': {'documentation': REPO + contract_file},
        'usage_examples': [{'title': 'Example query',
                            'description': 'Query the product through its listing address.',
                            'query': example}],
        'data_dictionary': {'featured': {'database': db,
                            'objects': [{'name': obj, 'schema': sch, 'domain': 'TABLE'}]}},
        'organization_profile': 'INTERNAL',
        'organization_targets': targets,
        'support_contact': email(c['consumption'].get('support')),
        'approver_contact': email(c['consumption'].get('support')),
        # Only the provider's own region: other regions would need auto-fulfillment,
        # which a one-region workshop does not need.
        'locations': {'access_regions': [{'name': 'PUBLIC.' + region}]},
    }
    if request_approval:
        m['request_approval_type'] = 'REQUEST_AND_APPROVE_IN_SNOWFLAKE'
    return yaml.safe_dump(m, sort_keys=False, allow_unicode=True, width=1000)
$$;

-- Every domain may use the standards and read the contract registry.
GRANT USAGE ON DATABASE WS_GOVERNANCE_DB TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON DATABASE WS_GOVERNANCE_DB TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON DATABASE WS_GOVERNANCE_DB TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON SCHEMA WS_GOVERNANCE_DB.STANDARDS TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON SCHEMA WS_GOVERNANCE_DB.STANDARDS TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON SCHEMA WS_GOVERNANCE_DB.STANDARDS TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON FUNCTION PAST_DUE_COUNT(TABLE(DATE)) TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON FUNCTION PAST_DUE_COUNT(TABLE(DATE)) TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON FUNCTION PAST_DUE_COUNT(TABLE(DATE)) TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON PROCEDURE REGISTER_CONTRACT(VARCHAR, BOOLEAN) TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON PROCEDURE REGISTER_CONTRACT(VARCHAR, BOOLEAN) TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON PROCEDURE REGISTER_CONTRACT(VARCHAR, BOOLEAN) TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON PROCEDURE CHECK_PRODUCT(VARCHAR) TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON PROCEDURE CHECK_PRODUCT(VARCHAR) TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON PROCEDURE CHECK_PRODUCT(VARCHAR) TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON PROCEDURE LISTING_MANIFEST(VARCHAR, ARRAY, BOOLEAN, VARCHAR) TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON PROCEDURE LISTING_MANIFEST(VARCHAR, ARRAY, BOOLEAN, VARCHAR) TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON PROCEDURE LISTING_MANIFEST(VARCHAR, ARRAY, BOOLEAN, VARCHAR) TO ROLE WS_FINANCE_CONSUMER;
GRANT SELECT ON TABLE DATA_CONTRACTS TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE DATA_CONTRACTS TO ROLE WS_RISK_PROVIDER;
GRANT SELECT ON TABLE DATA_CONTRACTS TO ROLE WS_FINANCE_CONSUMER;
GRANT SELECT ON TABLE KEY_DATES TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE KEY_DATES TO ROLE WS_RISK_PROVIDER;
GRANT SELECT ON TABLE KEY_DATES TO ROLE WS_FINANCE_CONSUMER;
-- Domain owners label their own products with the enterprise tags.
GRANT APPLY ON TAG DOMAIN     TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT APPLY ON TAG DOMAIN     TO ROLE WS_RISK_PROVIDER;
GRANT APPLY ON TAG DOMAIN     TO ROLE WS_FINANCE_CONSUMER;
GRANT APPLY ON TAG DATA_OWNER TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT APPLY ON TAG DATA_OWNER TO ROLE WS_RISK_PROVIDER;
GRANT APPLY ON TAG DATA_OWNER TO ROLE WS_FINANCE_CONSUMER;
GRANT APPLY ON CONTACT PROCUREMENT_DATA_TEAM TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT APPLY ON CONTACT RISK_DATA_TEAM        TO ROLE WS_RISK_PROVIDER;
GRANT APPLY ON CONTACT FINANCE_DATA_TEAM     TO ROLE WS_FINANCE_CONSUMER;

USE ROLE ACCOUNTADMIN;

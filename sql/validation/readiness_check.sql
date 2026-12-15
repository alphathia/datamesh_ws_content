-- =============================================================================
-- READINESS CHECK - is my account ready for the workshop?
-- =============================================================================
-- HOW TO RUN: open this file in your Git workspace, set the role to ACCOUNTADMIN,
-- click Run All. It changes no data and creates nothing. Run it as often as you like.
--
-- EXPECTED RESULT: one table. The first row reads
--     R00  OVERALL  READY  ...  PASS
-- followed by 22 rows (R01 to R22), every RESULT = PASS.
--
-- IF OVERALL SAYS NOT READY: its FIX column names the ROOT CAUSE row(s). Fix those
-- first, using their FIX column, then run this check again. One broken object can
-- make several rows fail; those follow-on rows say "NOT TESTED ... (see Rxx)" and
-- point at the root cause, so you only need to fix the root cause.
--
-- WHY "USE SECONDARY ROLES NONE"?
-- Snowsight normally activates ALL the roles you have at once: your chosen role is
-- the "primary" role and every other role you hold is "secondary". Because you hold
-- ACCOUNTADMIN and the domain roles, a test run as WS_FINANCE_CONSUMER would silently
-- borrow their privileges and see everything. Every access test below therefore
-- switches secondary roles OFF, so it sees exactly what the Finance team would see.
-- At the end the check switches back to ACCOUNTADMIN with secondary roles ALL.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

EXECUTE IMMEDIATE $$
DECLARE
  rows_out   ARRAY DEFAULT ARRAY_CONSTRUCT();
  fix_dep    VARCHAR;
  n          INTEGER;
  fp_ok      INTEGER;
  a          VARCHAR;
  v          VARCHAR;
  ok         BOOLEAN;
  cause      VARCHAR;
  fix        VARCHAR;
  ok03       BOOLEAN DEFAULT FALSE;
  ok05       BOOLEAN DEFAULT FALSE;
  has_proc   BOOLEAN DEFAULT FALSE;
  has_risk   BOOLEAN DEFAULT FALSE;
  has_fin    BOOLEAN DEFAULT FALSE;
  has_gov    BOOLEAN DEFAULT FALSE;
  pct        NUMBER(10,2);
  hi         NUMBER(18,2);
  tot        NUMBER(18,2);
  nsup       INTEGER;
  st_master  VARCHAR DEFAULT 'MISSING';
  st_open    VARCHAR DEFAULT 'MISSING';
  st_risk    VARCHAR DEFAULT 'MISSING';
  n_lib      INTEGER DEFAULT 0;
  n_x        INTEGER DEFAULT 0;
  rw_master  INTEGER DEFAULT 0;
  rw_open    INTEGER DEFAULT 0;
  rw_risk    INTEGER DEFAULT 0;
  res        RESULTSET;
BEGIN
  -- A warehouse is needed for the row counts. Use the workshop warehouse if it exists.
  BEGIN
    EXECUTE IMMEDIATE 'USE WAREHOUSE WS_DM_WH';
  EXCEPTION WHEN OTHER THEN
    BEGIN EXECUTE IMMEDIATE 'USE WAREHOUSE COMPUTE_WH'; EXCEPTION WHEN OTHER THEN NULL; END;
  END;

  -- R01 Domain roles -----------------------------------------------------------
  LET r1 RESULTSET := (SHOW ROLES LIKE 'WS\\_%');
  LET c1 CURSOR FOR r1;
  FOR r IN c1 DO
    IF (r."name" = 'WS_PROCUREMENT_PROVIDER') THEN has_proc := TRUE; END IF;
    IF (r."name" = 'WS_RISK_PROVIDER')        THEN has_risk := TRUE; END IF;
    IF (r."name" = 'WS_FINANCE_CONSUMER')     THEN has_fin  := TRUE; END IF;
    IF (r."name" = 'WS_DATA_GOVERNOR')        THEN has_gov  := TRUE; END IF;
  END FOR;
  n := IFF(has_proc, 1, 0) + IFF(has_risk, 1, 0) + IFF(has_fin, 1, 0) + IFF(has_gov, 1, 0);
  a := n::VARCHAR;
  IF (n < 4) THEN
    a := a || ' (missing: ' || ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(
           IFF(has_proc, NULL, 'WS_PROCUREMENT_PROVIDER'), IFF(has_risk, NULL, 'WS_RISK_PROVIDER'),
           IFF(has_fin, NULL, 'WS_FINANCE_CONSUMER'), IFF(has_gov, NULL, 'WS_DATA_GOVERNOR')), ', ') || ')';
  END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R01', 'chk', 'Four domain roles exist',
      'exp', '4', 'act', :a, 'ok', :n = 4,
      'fix', 'A domain role is missing. Run snowsight/01_setup.sql again: it re-creates the four roles and grants them to you.'));

  -- R02 Warehouse --------------------------------------------------------------
  n := 0;
  LET r2 RESULTSET := (SHOW WAREHOUSES LIKE 'WS_DM_WH');
  LET c2 CURSOR FOR r2;
  FOR r IN c2 DO n := n + 1; END FOR;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R02', 'chk', 'Warehouse WS_DM_WH exists',
      'exp', '1', 'act', n::VARCHAR, 'ok', n = 1,
      'fix', 'The workshop warehouse is missing. Run snowsight/01_setup.sql again: it re-creates WS_DM_WH.'));

  -- R03 SAP bronze: rows and original content ----------------------------------
  BEGIN
    SELECT x.N, x.F INTO :n, :fp_ok FROM (SELECT
        (SELECT COUNT(*) FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors")
      + (SELECT COUNT(*) FROM S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials")
      + (SELECT COUNT(*) FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders")
      + (SELECT COUNT(*) FROM S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials") AS N,
        IFF((SELECT HASH_AGG(*) FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors") = 8835459071979370112, 1, 0)
      + IFF((SELECT HASH_AGG(*) FROM S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials") = -4331891649563533992, 1, 0)
      + IFF((SELECT HASH_AGG(*) FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders") = -1109194770782386673, 1, 0)
      + IFF((SELECT HASH_AGG(*) FROM S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials") = -8473180998701889656, 1, 0) AS F) x;
    a := n::VARCHAR || ' rows, ' || fp_ok::VARCHAR || '/4 tables unchanged';
    ok03 := (n = 219 AND fp_ok = 4);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: an SAP snapshot database or table does not exist'; ok03 := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R03', 'chk', 'Bronze: SAP BDC snapshot loaded and unchanged',
      'exp', '219 rows, 4/4 tables unchanged', 'act', :a, 'ok', :ok03,
      'fix', 'SAP snapshot missing or changed. Run snowsight/01_setup.sql again: it re-creates the SAP tables and reloads any whose content differs from the original.'));

  -- R04 External bronze --------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.REGIONS_EXTERNAL)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.TRADE_DATA_EXTERNAL)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.CUSTOMER_CONTRACTS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.RISK_SCORES_PREDICTIONS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.SUPPLIER_LINKS_PREDICTIONS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.BOTTLENECKS_PREDICTIONS) AS N) x;
    a := n::VARCHAR; ok := (n = 648);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: a table in WS_RISK_DB.BRONZE does not exist'; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R04', 'chk', 'Bronze: external risk data loaded (WS_RISK_DB.BRONZE)',
      'exp', '648', 'act', :a, 'ok', :ok,
      'fix', 'External risk data missing or incomplete. Run snowsight/01_setup.sql again: it reloads all six tables in WS_RISK_DB.BRONZE.'));

  -- R05 Silver views -----------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT (SELECT COUNT(*) FROM WS_PROCUREMENT_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER')
         + (SELECT COUNT(*) FROM WS_RISK_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER') AS N) x;
    a := n::VARCHAR; ok05 := (n = 6);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: a domain database does not exist'; ok05 := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R05', 'chk', 'Silver: domain-private views (Procurement 3, Risk 3)',
      'exp', '6', 'act', :a, 'ok', :ok05,
      'fix', 'Silver views missing. Run snowsight/01_setup.sql again: it re-creates them.'));

  -- R06-R11 Gold dynamic tables: exist, active and refreshed -------------------
  LET r6 RESULTSET := (SHOW DYNAMIC TABLES IN ACCOUNT);
  LET c6 CURSOR FOR r6;
  FOR r IN c6 DO
    v := CASE WHEN r."data_timestamp" IS NULL THEN 'NEVER REFRESHED'
              WHEN r."scheduling_state" <> 'ACTIVE' THEN r."scheduling_state"
              ELSE 'ACTIVE, REFRESHED' END;
    IF (r."database_name" = 'WS_PROCUREMENT_DB' AND r."schema_name" = 'GOLD' AND r."name" = 'DP_SUPPLIER_MASTER_V1') THEN
      st_master := v; rw_master := r."rows";
    ELSEIF (r."database_name" = 'WS_PROCUREMENT_DB' AND r."schema_name" = 'GOLD' AND r."name" = 'DP_OPEN_PURCHASE_ORDERS_V1') THEN
      st_open := v; rw_open := r."rows";
    ELSEIF (r."database_name" = 'WS_RISK_DB' AND r."schema_name" = 'GOLD' AND r."name" = 'DP_SUPPLIER_RISK_V1') THEN
      st_risk := v; rw_risk := r."rows";
    END IF;
  END FOR;

  -- DP_SUPPLIER_MASTER_V1
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R06', 'chk', 'Gold: dynamic table DP_SUPPLIER_MASTER_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_master = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_master <> 'MISSING',
      'fix', 'Dynamic table missing. Run snowsight/01_setup.sql again: it re-creates and refreshes it.'));
  IF (st_master = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R06)'; cause := 'R06'; fix := 'Fix R06 first, then run this check again.';
  ELSE
    a := st_master || ', ' || rw_master || ' rows'; cause := NULL;
    fix := 'Dynamic table suspended, not refreshed or incomplete. Run snowsight/01_setup.sql again: it resumes and refreshes it.';
  END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R07', 'chk', 'Gold: DP_SUPPLIER_MASTER_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 50 rows', 'act', :a, 'ok', (:st_master = 'ACTIVE, REFRESHED' AND :rw_master = 50),
      'fix', :fix, 'cause', :cause));

  -- DP_OPEN_PURCHASE_ORDERS_V1
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R08', 'chk', 'Gold: dynamic table DP_OPEN_PURCHASE_ORDERS_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_open = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_open <> 'MISSING',
      'fix', 'Dynamic table missing. Run snowsight/01_setup.sql again: it re-creates and refreshes it.'));
  IF (st_open = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R08)'; cause := 'R08'; fix := 'Fix R08 first, then run this check again.';
  ELSE
    a := st_open || ', ' || rw_open || ' rows'; cause := NULL;
    fix := 'Dynamic table suspended, not refreshed or incomplete. Run snowsight/01_setup.sql again: it resumes and refreshes it.';
  END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R09', 'chk', 'Gold: DP_OPEN_PURCHASE_ORDERS_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 35 rows', 'act', :a, 'ok', (:st_open = 'ACTIVE, REFRESHED' AND :rw_open = 35),
      'fix', :fix, 'cause', :cause));

  -- DP_SUPPLIER_RISK_V1
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R10', 'chk', 'Gold: dynamic table DP_SUPPLIER_RISK_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_risk = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_risk <> 'MISSING',
      'fix', 'Dynamic table missing. Run snowsight/01_setup.sql again: it re-creates and refreshes it.'));
  IF (st_risk = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R10)'; cause := 'R10'; fix := 'Fix R10 first, then run this check again.';
  ELSE
    a := st_risk || ', ' || rw_risk || ' rows'; cause := NULL;
    fix := 'Dynamic table suspended, not refreshed or incomplete. Run snowsight/01_setup.sql again: it resumes and refreshes it.';
  END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R11', 'chk', 'Gold: DP_SUPPLIER_RISK_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 50 rows', 'act', :a, 'ok', (:st_risk = 'ACTIVE, REFRESHED' AND :rw_risk = 50),
      'fix', :fix, 'cause', :cause));

  -- R12 Checkpoint: share of open order value with HIGH or CRITICAL suppliers ---
  cause := NULL;
  fix := 'The checkpoint differs, so source data was changed. Run snowsight/01_setup.sql again: it reloads the SAP and risk data and refreshes the gold tables.';
  IF (st_open = 'MISSING' OR st_risk = 'MISSING') THEN
    cause := IFF(st_open = 'MISSING', 'R08', 'R10');
    a := 'NOT TESTED: gold table missing (see ' || cause || ')'; ok := FALSE;
    fix := 'Fix ' || cause || ' first, then run this check again.';
  ELSE
    BEGIN
      SELECT ROUND(100 * SUM(IFF(r.IS_HIGH_RISK, o.OPEN_ORDER_VALUE, 0)) / NULLIF(SUM(o.OPEN_ORDER_VALUE), 0), 2),
             SUM(IFF(r.IS_HIGH_RISK, o.OPEN_ORDER_VALUE, 0)),
             SUM(o.OPEN_ORDER_VALUE),
             COUNT(DISTINCT IFF(r.IS_HIGH_RISK, o.VENDOR_ID, NULL))
        INTO :pct, :hi, :tot, :nsup
        FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 o
        LEFT JOIN WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1 r ON r.VENDOR_ID = o.VENDOR_ID;
      a := TO_CHAR(:pct, 'FM990.00') || '% | ' || TO_CHAR(:hi, 'FM999,999,990.00') || ' of '
           || TO_CHAR(:tot, 'FM999,999,990.00') || ' | ' || :nsup || ' suppliers';
      ok := (pct = 13.33 AND hi = 4939484.84 AND tot = 37057350.34 AND nsup = 4);
    EXCEPTION WHEN OTHER THEN
      a := 'CANNOT COMPUTE: a gold table cannot be read'; ok := FALSE;
      fix := 'Run snowsight/01_setup.sql again: it re-creates the gold tables and their grants.';
    END;
  END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R12', 'chk', 'Checkpoint: open order value with HIGH or CRITICAL suppliers',
      'exp', '13.33% | 4,939,484.84 of 37,057,350.34 | 4 suppliers', 'act', :a, 'ok', :ok, 'fix', :fix, 'cause', :cause));

  -- R13 Legacy report view -----------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO :n FROM WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK;
    a := n::VARCHAR; ok := (n = 50);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: the view or a table it reads does not exist'; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R13', 'chk', 'Legacy report WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK',
      'exp', '50', 'act', :a, 'ok', :ok,
      'fix', 'Legacy report missing. Run snowsight/01_setup.sql again: it re-creates the view.'));

  -- R14 Domain tags ------------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_PROCUREMENT_DB', 'DATABASE') = 'PROCUREMENT', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_RISK_DB', 'DATABASE') = 'RISK', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_FINANCE_DB', 'DATABASE') = 'FINANCE', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_GOVERNANCE_DB', 'DATABASE') = 'GOVERNANCE', 1, 0) AS N) x;
    a := n::VARCHAR; ok := (n = 4);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: the DOMAIN tag or a domain database does not exist'; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R14', 'chk', 'Governance: DOMAIN tag set on the four domain databases',
      'exp', '4', 'act', :a, 'ok', :ok,
      'fix', 'Domain tags missing. Run snowsight/01_setup.sql again: the governor role re-creates and re-applies them.'));

  -- R15 INTERNAL organisation profile (needed for internal listings, Labs 2 and 3)
  n := 0;
  BEGIN
    LET r15 RESULTSET := (SHOW ORGANIZATION PROFILES);
    LET c15 CURSOR FOR r15;
    FOR r IN c15 DO
      IF (r."name" = 'INTERNAL') THEN n := n + 1; END IF;
    END FOR;
    a := IFF(n > 0, 'INTERNAL', 'NOT FOUND');
  EXCEPTION WHEN OTHER THEN a := 'NOT FOUND';
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R15', 'chk', 'Organisation profile INTERNAL exists',
      'exp', 'INTERNAL', 'act', :a, 'ok', :a = 'INTERNAL',
      'fix', 'Pre-work step 6: Data sharing > Internal sharing > Create listing, then Cancel. Wait one minute and run this check again.'));

  -- R22 Governance standards library (needed from Lab 1 onwards) ----------------
  BEGIN
    LET rd RESULTSET := (SHOW DATA METRIC FUNCTIONS LIKE 'PAST_DUE_COUNT' IN SCHEMA WS_GOVERNANCE_DB.STANDARDS);
    LET cd CURSOR FOR rd;
    FOR r IN cd DO n_lib := n_lib + 1; END FOR;
    LET rk RESULTSET := (SHOW CONTACTS IN SCHEMA WS_GOVERNANCE_DB.STANDARDS);
    LET ck CURSOR FOR rk;
    FOR r IN ck DO
      IF (r."name" IN ('PROCUREMENT_DATA_TEAM', 'RISK_DATA_TEAM', 'FINANCE_DATA_TEAM')) THEN n_lib := n_lib + 1; END IF;
    END FOR;
    SELECT x.N INTO :n_x FROM (SELECT
        (SELECT COUNT(*) FROM WS_GOVERNANCE_DB.INFORMATION_SCHEMA.PROCEDURES
          WHERE PROCEDURE_SCHEMA = 'STANDARDS' AND PROCEDURE_NAME IN ('REGISTER_CONTRACT', 'CHECK_PRODUCT'))
      + (SELECT COUNT(*) FROM WS_GOVERNANCE_DB.STANDARDS.KEY_DATES WHERE KEY_DATE_NAME = 'QUALITY_KEY_DATE')
      + (SELECT COUNT(*) FROM WS_GOVERNANCE_DB.INFORMATION_SCHEMA.TABLES
          WHERE TABLE_SCHEMA = 'STANDARDS' AND TABLE_NAME = 'DATA_CONTRACTS') AS N) x;
    n_lib := n_lib + n_x;
    a := n_lib::VARCHAR;
  EXCEPTION WHEN OTHER THEN a := 'MISSING: WS_GOVERNANCE_DB.STANDARDS cannot be read';
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R22', 'chk', 'Governance: standards library (quality check, contract procedures, contacts, key date, registry)',
      'exp', '8', 'act', :a, 'ok', :a = '8',
      'fix', 'The governance standards library is incomplete. Run snowsight/01_setup.sql again: it re-creates the missing objects and keeps the checks you attached in Lab 1.'));

  -- R16-R21 Access boundaries, tested with secondary roles OFF ------------------
  -- Each test: switch to the domain role, switch secondary roles off, run one query.
  -- DENIED  = Snowflake answered "does not exist or not authorized" (error 2003).
  -- A test only runs when its role and its target object exist (checked above);
  -- otherwise a missing object would look exactly like a correct denial.

  -- R16 Finance -> bronze (SAP purchase orders)
  cause := NULL;
  fix := 'Finance can read SAP bronze: an extra grant was added outside the workshop. Run snowsight/99_remove_setup.sql, then the pre-work steps 3 to 7 again.';
  IF (NOT has_fin) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (NOT ok03) THEN
    a := 'NOT TESTED: SAP table missing (see R03)'; cause := 'R03';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"';
        a := 'ALLOWED';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R16', 'chk', 'Access: WS_FINANCE_CONSUMER cannot query bronze (SAP purchase orders)',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix, 'cause', :cause));

  -- R17 Finance -> Procurement silver
  cause := NULL;
  fix := 'Finance can read Procurement silver: an extra grant was added outside the workshop. Run snowsight/99_remove_setup.sql, then the pre-work steps 3 to 7 again.';
  IF (NOT has_fin) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (NOT ok05) THEN
    a := 'NOT TESTED: silver views missing (see R05)'; cause := 'R05';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER';
        a := 'ALLOWED';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R17', 'chk', 'Access: WS_FINANCE_CONSUMER cannot query Procurement silver',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix, 'cause', :cause));

  -- R18 Finance -> Procurement gold (no access yet: it comes through a listing in Lab 3)
  cause := NULL;
  fix := 'Finance can read Procurement gold directly: an extra grant was added outside the workshop. Run snowsight/99_remove_setup.sql, then the pre-work steps 3 to 7 again.';
  IF (NOT has_fin) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (st_open = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R08)'; cause := 'R08';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1';
        a := 'ALLOWED';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R18', 'chk', 'Access: WS_FINANCE_CONSUMER cannot yet query Procurement gold',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix, 'cause', :cause));

  -- R19 Risk -> Procurement silver (domains keep silver private from each other)
  cause := NULL;
  fix := 'Risk can read Procurement silver: an extra grant was added outside the workshop. Run snowsight/99_remove_setup.sql, then the pre-work steps 3 to 7 again.';
  IF (NOT has_risk) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (NOT ok05) THEN
    a := 'NOT TESTED: silver views missing (see R05)'; cause := 'R05';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_RISK_PROVIDER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER';
        a := 'ALLOWED';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R19', 'chk', 'Access: WS_RISK_PROVIDER cannot query Procurement silver',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix, 'cause', :cause));

  -- R20 Procurement -> its own gold
  cause := NULL;
  fix := 'Procurement cannot read its own gold. Run snowsight/01_setup.sql again: it restores ownership of the domain database and its schemas.';
  IF (NOT has_proc) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (st_open = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R08)'; cause := 'R08';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_PROCUREMENT_PROVIDER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      EXECUTE IMMEDIATE 'USE WAREHOUSE WS_DM_WH';
      BEGIN
        LET q1 RESULTSET := (EXECUTE IMMEDIATE 'SELECT COUNT(*) AS N FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1');
        LET k1 CURSOR FOR q1;
        OPEN k1; FETCH k1 INTO n; CLOSE k1;
        a := 'ALLOWED, ' || n || ' rows';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R20', 'chk', 'Access: WS_PROCUREMENT_PROVIDER can query its own gold',
      'exp', 'ALLOWED, 35 rows', 'act', :a, 'ok', :a = 'ALLOWED, 35 rows', 'fix', :fix, 'cause', :cause));

  -- R21 Risk -> its own gold
  cause := NULL;
  fix := 'Risk cannot read its own gold. Run snowsight/01_setup.sql again: it restores ownership of the domain database and its schemas.';
  IF (NOT has_risk) THEN
    a := 'NOT TESTED: role missing (see R01)'; cause := 'R01';
  ELSEIF (st_risk = 'MISSING') THEN
    a := 'NOT TESTED: table missing (see R10)'; cause := 'R10';
  ELSE
    BEGIN
      EXECUTE IMMEDIATE 'USE ROLE WS_RISK_PROVIDER';
      EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
      EXECUTE IMMEDIATE 'USE WAREHOUSE WS_DM_WH';
      BEGIN
        LET q2 RESULTSET := (EXECUTE IMMEDIATE 'SELECT COUNT(*) AS N FROM WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1');
        LET k2 CURSOR FOR q2;
        OPEN k2; FETCH k2 INTO n; CLOSE k2;
        a := 'ALLOWED, ' || n || ' rows';
      EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
      END;
    EXCEPTION WHEN OTHER THEN
      a := 'ROLE NOT GRANTED TO YOU';
      fix := 'Run snowsight/01_setup.sql again: it grants the four domain roles to your user.';
    END;
    EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  END IF;
  IF (cause IS NOT NULL) THEN fix := 'Fix ' || cause || ' first, then run this check again.'; END IF;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R21', 'chk', 'Access: WS_RISK_PROVIDER can query its own gold',
      'exp', 'ALLOWED, 50 rows', 'act', :a, 'ok', :a = 'ALLOWED, 50 rows', 'fix', :fix, 'cause', :cause));

  -- Back to normal: ACCOUNTADMIN with all secondary roles.
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  EXECUTE IMMEDIATE 'USE SECONDARY ROLES ALL';

  -- Result table ----------------------------------------------------------------
  LET j VARCHAR := TO_JSON(rows_out);
  res := (
    WITH c AS (
      SELECT f.value:id::VARCHAR AS CHECK_ID, f.value:chk::VARCHAR AS CHECK_NAME,
             f.value:exp::VARCHAR AS EXPECTED, f.value:act::VARCHAR AS ACTUAL,
             IFF(f.value:ok::BOOLEAN, 'PASS', 'FAIL') AS RESULT,
             IFF(f.value:ok::BOOLEAN, '', f.value:fix::VARCHAR) AS FIX,
             f.value:cause::VARCHAR AS CAUSE
      FROM TABLE(FLATTEN(INPUT => PARSE_JSON(:j))) f
    ),
    s AS (
      SELECT COUNT_IF(RESULT = 'FAIL') AS N_FAIL,
             LISTAGG(IFF(RESULT = 'FAIL' AND CAUSE IS NULL, CHECK_ID, NULL), ', ') WITHIN GROUP (ORDER BY CHECK_ID) AS ROOTS
      FROM c
    )
    SELECT 'R00' AS CHECK_ID, 'OVERALL' AS CHECK_NAME, 'READY' AS EXPECTED,
           IFF(N_FAIL = 0, 'READY', 'NOT READY') AS ACTUAL,
           IFF(N_FAIL = 0, 'PASS', 'FAIL') AS RESULT,
           IFF(N_FAIL = 0, 'You are ready for the workshop.',
               N_FAIL || ' check(s) failed. Root cause: ' || ROOTS || '. Fix '
               || IFF(CONTAINS(ROOTS, ','), 'those rows', 'that row') || ' first (see its FIX column), then run this check again.') AS FIX
    FROM s
    UNION ALL
    SELECT CHECK_ID, CHECK_NAME, EXPECTED, ACTUAL, RESULT, FIX FROM c
    ORDER BY CHECK_ID
  );
  RETURN TABLE(res);
END;
$$;

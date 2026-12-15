-- =============================================================================
-- READINESS CHECK - is my account ready for the workshop?
-- =============================================================================
-- HOW TO RUN: open this file in your Git workspace, set the role to ACCOUNTADMIN,
-- click Run All. It changes no data and creates nothing. Run it as often as you like.
--
-- EXPECTED RESULT: one table. The first row reads
--     R00  OVERALL  READY  ...  PASS
-- followed by 21 rows, every RESULT = PASS.
-- If OVERALL says NOT READY, do what the FIX column of the first FAIL row says,
-- then run this check again.
--
-- WHY "USE SECONDARY ROLES NONE"?
-- Snowsight normally activates ALL the roles you have at once: your chosen role is
-- the "primary" role and every other role you hold is "secondary". Because you hold
-- ACCOUNTADMIN, a test run as WS_FINANCE_CONSUMER would silently borrow ACCOUNTADMIN's
-- privileges and see everything. Every access test below therefore switches secondary
-- roles OFF, so it sees exactly what the Finance team would see, and nothing more.
-- At the end the check switches back to ACCOUNTADMIN with secondary roles ALL.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

EXECUTE IMMEDIATE $$
DECLARE
  rows_out   ARRAY DEFAULT ARRAY_CONSTRUCT();
  fix_setup  VARCHAR DEFAULT 'Run snowsight/01_setup.sql again (Run All), then run this check again.';
  fix_prof   VARCHAR DEFAULT 'Pre-work step 6: Data sharing > Internal sharing > Create listing, then Cancel. Wait one minute and run this check again.';
  n          INTEGER;
  n2         INTEGER;
  fp_ok      INTEGER;
  a          VARCHAR;
  v          VARCHAR;
  ok         BOOLEAN;
  pct        NUMBER(10,2);
  hi         NUMBER(18,2);
  tot        NUMBER(18,2);
  nsup       INTEGER;
  st_master  VARCHAR DEFAULT 'MISSING';
  st_open    VARCHAR DEFAULT 'MISSING';
  st_risk    VARCHAR DEFAULT 'MISSING';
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
  n := 0;
  LET r1 RESULTSET := (SHOW ROLES LIKE 'WS\\_%');
  LET c1 CURSOR FOR r1;
  FOR r IN c1 DO
    IF (r."name" IN ('WS_PROCUREMENT_PROVIDER', 'WS_RISK_PROVIDER', 'WS_FINANCE_CONSUMER', 'WS_DATA_GOVERNOR')) THEN n := n + 1; END IF;
  END FOR;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R01', 'chk', 'Four domain roles exist',
      'exp', '4', 'act', n::VARCHAR, 'ok', n = 4, 'fix', :fix_setup));

  -- R02 Warehouse --------------------------------------------------------------
  n := 0;
  LET r2 RESULTSET := (SHOW WAREHOUSES LIKE 'WS_DM_WH');
  LET c2 CURSOR FOR r2;
  FOR r IN c2 DO n := n + 1; END FOR;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R02', 'chk', 'Warehouse WS_DM_WH exists',
      'exp', '1', 'act', n::VARCHAR, 'ok', n = 1, 'fix', :fix_setup));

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
    ok := (n = 219 AND fp_ok = 4);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R03', 'chk', 'Bronze: SAP BDC snapshot loaded and unchanged',
      'exp', '219 rows, 4/4 tables unchanged', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

  -- R04 External bronze --------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.REGIONS_EXTERNAL)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.TRADE_DATA_EXTERNAL)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.CUSTOMER_CONTRACTS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.RISK_SCORES_PREDICTIONS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.SUPPLIER_LINKS_PREDICTIONS)
         + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.BOTTLENECKS_PREDICTIONS) AS N) x;
    a := n::VARCHAR; ok := (n = 648);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R04', 'chk', 'Bronze: external risk data loaded (WS_RISK_DB.BRONZE)',
      'exp', '648', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

  -- R05 Silver views -----------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT (SELECT COUNT(*) FROM WS_PROCUREMENT_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER')
         + (SELECT COUNT(*) FROM WS_RISK_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER') AS N) x;
    a := n::VARCHAR; ok := (n = 6);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R05', 'chk', 'Silver: domain-private views (Procurement 3, Risk 3)',
      'exp', '6', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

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
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R06', 'chk', 'Gold: dynamic table DP_SUPPLIER_MASTER_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_master = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_master <> 'MISSING', 'fix', :fix_setup));
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R07', 'chk', 'Gold: DP_SUPPLIER_MASTER_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 50 rows', 'act', :st_master || ', ' || :rw_master || ' rows',
      'ok', (:st_master = 'ACTIVE, REFRESHED' AND :rw_master = 50), 'fix', :fix_setup));
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R08', 'chk', 'Gold: dynamic table DP_OPEN_PURCHASE_ORDERS_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_open = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_open <> 'MISSING', 'fix', :fix_setup));
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R09', 'chk', 'Gold: DP_OPEN_PURCHASE_ORDERS_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 35 rows', 'act', :st_open || ', ' || :rw_open || ' rows',
      'ok', (:st_open = 'ACTIVE, REFRESHED' AND :rw_open = 35), 'fix', :fix_setup));
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R10', 'chk', 'Gold: dynamic table DP_SUPPLIER_RISK_V1 exists',
      'exp', 'EXISTS', 'act', IFF(:st_risk = 'MISSING', 'MISSING', 'EXISTS'), 'ok', :st_risk <> 'MISSING', 'fix', :fix_setup));
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R11', 'chk', 'Gold: DP_SUPPLIER_RISK_V1 is active and refreshed',
      'exp', 'ACTIVE, REFRESHED, 50 rows', 'act', :st_risk || ', ' || :rw_risk || ' rows',
      'ok', (:st_risk = 'ACTIVE, REFRESHED' AND :rw_risk = 50), 'fix', :fix_setup));

  -- R12 Checkpoint: share of open order value with HIGH or CRITICAL suppliers ---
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
  EXCEPTION WHEN OTHER THEN a := 'CANNOT COMPUTE: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R12', 'chk', 'Checkpoint: open order value with HIGH or CRITICAL suppliers',
      'exp', '13.33% | 4,939,484.84 of 37,057,350.34 | 4 suppliers', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

  -- R13 Legacy report view -----------------------------------------------------
  BEGIN
    SELECT COUNT(*) INTO :n FROM WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK;
    a := n::VARCHAR; ok := (n = 50);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R13', 'chk', 'Legacy report WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK',
      'exp', '50', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

  -- R14 Domain tags ------------------------------------------------------------
  BEGIN
    SELECT x.N INTO :n FROM (SELECT IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_PROCUREMENT_DB', 'DATABASE') = 'PROCUREMENT', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_RISK_DB', 'DATABASE') = 'RISK', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_FINANCE_DB', 'DATABASE') = 'FINANCE', 1, 0)
         + IFF(SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN', 'WS_GOVERNANCE_DB', 'DATABASE') = 'GOVERNANCE', 1, 0) AS N) x;
    a := n::VARCHAR; ok := (n = 4);
  EXCEPTION WHEN OTHER THEN a := 'MISSING: ' || SQLERRM; ok := FALSE;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R14', 'chk', 'Governance: DOMAIN tag set on the four domain databases',
      'exp', '4', 'act', :a, 'ok', :ok, 'fix', :fix_setup));

  -- R15 INTERNAL organisation profile (needed for internal listings, Labs 2 and 3)
  n := 0;
  BEGIN
    LET r15 RESULTSET := (SHOW ORGANIZATION PROFILES);
    LET c15 CURSOR FOR r15;
    FOR r IN c15 DO
      IF (r."name" = 'INTERNAL') THEN n := n + 1; END IF;
    END FOR;
    a := IFF(n > 0, 'INTERNAL', 'NOT FOUND');
  EXCEPTION WHEN OTHER THEN a := 'NOT FOUND: ' || SQLERRM;
  END;
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R15', 'chk', 'Organisation profile INTERNAL exists',
      'exp', 'INTERNAL', 'act', :a, 'ok', :a = 'INTERNAL', 'fix', :fix_prof));

  -- R16-R21 Access boundaries, tested with secondary roles OFF ------------------
  -- Each test: switch to the domain role, switch secondary roles off, run one query.
  -- DENIED means Snowflake answered "does not exist or not authorized" (error 2003).

  -- R16 Finance -> bronze (SAP purchase orders)
  BEGIN
    EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
    EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"';
      a := 'ALLOWED';
    EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
    END;
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R16', 'chk', 'Access: WS_FINANCE_CONSUMER cannot query bronze (SAP purchase orders)',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix_setup));

  -- R17 Finance -> Procurement silver
  BEGIN
    EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
    EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER';
      a := 'ALLOWED';
    EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
    END;
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R17', 'chk', 'Access: WS_FINANCE_CONSUMER cannot query Procurement silver',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix_setup));

  -- R18 Finance -> Procurement gold (no listing yet: access comes in Lab 3)
  BEGIN
    EXECUTE IMMEDIATE 'USE ROLE WS_FINANCE_CONSUMER';
    EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1';
      a := 'ALLOWED';
    EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
    END;
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R18', 'chk', 'Access: WS_FINANCE_CONSUMER cannot yet query Procurement gold',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix_setup));

  -- R19 Risk -> Procurement silver (domains keep silver private from each other)
  BEGIN
    EXECUTE IMMEDIATE 'USE ROLE WS_RISK_PROVIDER';
    EXECUTE IMMEDIATE 'USE SECONDARY ROLES NONE';
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER';
      a := 'ALLOWED';
    EXCEPTION WHEN OTHER THEN a := IFF(SQLCODE = 2003, 'DENIED', 'ERROR ' || SQLCODE);
    END;
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R19', 'chk', 'Access: WS_RISK_PROVIDER cannot query Procurement silver',
      'exp', 'DENIED', 'act', :a, 'ok', :a = 'DENIED', 'fix', :fix_setup));

  -- R20 Procurement -> its own gold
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
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R20', 'chk', 'Access: WS_PROCUREMENT_PROVIDER can query its own gold',
      'exp', 'ALLOWED, 35 rows', 'act', :a, 'ok', :a = 'ALLOWED, 35 rows', 'fix', :fix_setup));

  -- R21 Risk -> its own gold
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
  EXCEPTION WHEN OTHER THEN a := 'ROLE NOT AVAILABLE';
  END;
  EXECUTE IMMEDIATE 'USE ROLE ACCOUNTADMIN';
  rows_out := ARRAY_APPEND(rows_out, OBJECT_CONSTRUCT('id', 'R21', 'chk', 'Access: WS_RISK_PROVIDER can query its own gold',
      'exp', 'ALLOWED, 50 rows', 'act', :a, 'ok', :a = 'ALLOWED, 50 rows', 'fix', :fix_setup));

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
             IFF(f.value:ok::BOOLEAN, '', f.value:fix::VARCHAR) AS FIX
      FROM TABLE(FLATTEN(INPUT => PARSE_JSON(:j))) f
    )
    SELECT 'R00' AS CHECK_ID, 'OVERALL' AS CHECK_NAME, 'READY' AS EXPECTED,
           IFF(COUNT_IF(RESULT = 'FAIL') = 0, 'READY', 'NOT READY') AS ACTUAL,
           IFF(COUNT_IF(RESULT = 'FAIL') = 0, 'PASS', 'FAIL') AS RESULT,
           IFF(COUNT_IF(RESULT = 'FAIL') = 0, 'You are ready for the workshop.',
               COUNT_IF(RESULT = 'FAIL') || ' check(s) failed. Start with the first FAIL row below.') AS FIX
    FROM c
    UNION ALL
    SELECT * FROM c
    ORDER BY CHECK_ID
  );
  RETURN TABLE(res);
END;
$$;

-- =============================================================================
-- REMOVE THE SETUP - delete everything this workshop created in your account
-- =============================================================================
-- When: after the workshop, or to start again from a clean account.
-- How:  open this file in your Git workspace, role ACCOUNTADMIN, click Run All.
--       Takes about one minute. It cannot be undone (apart from UNDROP DATABASE
--       within the Time Travel period).
--
-- Removes: the workshop listings and shares (from Lab 2 onwards); databases
--   WS_PROCUREMENT_DB, WS_RISK_DB, WS_FINANCE_DB, WS_GOVERNANCE_DB, WS_LEGACY_BI_DB,
--   WS_EXT_CURATED_DATA (the Marketplace dataset from Lab 4), WS_DM_KIT; warehouse WS_DM_WH; the four WS_* roles; API integration WS_DM_GITHUB;
--   and the four S4_Z*_DP_DELTA_SHARING_V1 databases - UNLESS the sap_ws_202611
--   workshop is also installed (database DEMO_19865_DB), in which case they are kept.
-- Not touched: anything else in your account, including the INTERNAL organisation
--   profile, which Snowflake creates for the account and which is harmless.
--
-- EXPECTED RESULT (last statement): 7 rows, every RESULT = REMOVED
--   (the SAP snapshot row reads KEPT if sap_ws_202611 is installed).
-- AFTERWARDS: delete your Git workspace in the UI:
--   Workspaces > workspace selector > datamesh_ws > ... > Delete.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

-- Steps 1 to 4 run from the repository, while it still exists.
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/teardown/99_teardown.sql;

-- Step 5: the Git connection itself. Inline, because the repository is dropped here.
DROP DATABASE IF EXISTS WS_DM_KIT;
DROP INTEGRATION IF EXISTS WS_DM_GITHUB;

-- Verification: counts what is left. No warehouse is needed.
EXECUTE IMMEDIATE $$
DECLARE
  n_db INTEGER DEFAULT 0; n_s4 INTEGER DEFAULT 0; n_kit INTEGER DEFAULT 0; other_ws INTEGER DEFAULT 0;
  n_wh INTEGER DEFAULT 0; n_role INTEGER DEFAULT 0; n_int INTEGER DEFAULT 0; n_list INTEGER DEFAULT 0;
  res RESULTSET;
BEGIN
  LET r1 RESULTSET := (SHOW DATABASES);
  LET c1 CURSOR FOR r1;
  FOR r IN c1 DO
    IF (r."name" IN ('WS_PROCUREMENT_DB', 'WS_RISK_DB', 'WS_FINANCE_DB', 'WS_GOVERNANCE_DB', 'WS_LEGACY_BI_DB', 'WS_EXT_CURATED_DATA')) THEN n_db := n_db + 1; END IF;
    IF (r."name" IN ('S4_ZVENDORINFO_DP_DELTA_SHARING_V1', 'S4_ZMATERIALS_DP_DELTA_SHARING_V1',
                     'S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1', 'S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1')) THEN n_s4 := n_s4 + 1; END IF;
    IF (r."name" = 'WS_DM_KIT') THEN n_kit := n_kit + 1; END IF;
    IF (r."name" = 'DEMO_19865_DB') THEN other_ws := other_ws + 1; END IF;
  END FOR;
  LET r2 RESULTSET := (SHOW WAREHOUSES LIKE 'WS_DM_WH');
  LET c2 CURSOR FOR r2;
  FOR r IN c2 DO n_wh := n_wh + 1; END FOR;
  LET r3 RESULTSET := (SHOW ROLES LIKE 'WS\\_%');
  LET c3 CURSOR FOR r3;
  FOR r IN c3 DO
    IF (r."name" IN ('WS_PROCUREMENT_PROVIDER', 'WS_RISK_PROVIDER', 'WS_FINANCE_CONSUMER', 'WS_DATA_GOVERNOR')) THEN n_role := n_role + 1; END IF;
  END FOR;
  LET r4 RESULTSET := (SHOW INTEGRATIONS LIKE 'WS_DM_GITHUB');
  LET c4 CURSOR FOR r4;
  FOR r IN c4 DO n_int := n_int + 1; END FOR;
  LET r5 RESULTSET := (SHOW LISTINGS);
  LET c5 CURSOR FOR r5;
  FOR r IN c5 DO
    IF (STARTSWITH(r."name", 'DP_') OR STARTSWITH(r."name", 'WS_')) THEN n_list := n_list + 1; END IF;
  END FOR;
  res := (
    SELECT * FROM VALUES
      (1, 'Workshop listings (DP_*, WS_*)', :n_list, IFF(:n_list = 0, 'REMOVED', 'STILL PRESENT')),
      (2, 'Domain, legacy and Lab 4 databases (6)', :n_db, IFF(:n_db = 0, 'REMOVED', 'STILL PRESENT')),
      (3, 'SAP BDC snapshot databases (4)', :n_s4,
          IFF(:n_s4 = 0, 'REMOVED', IFF(:other_ws > 0, 'KEPT (used by sap_ws_202611)', 'STILL PRESENT'))),
      (4, 'Warehouse WS_DM_WH', :n_wh, IFF(:n_wh = 0, 'REMOVED', 'STILL PRESENT')),
      (5, 'Domain roles (4)', :n_role, IFF(:n_role = 0, 'REMOVED', 'STILL PRESENT')),
      (6, 'Repository database WS_DM_KIT', :n_kit, IFF(:n_kit = 0, 'REMOVED', 'STILL PRESENT')),
      (7, 'API integration WS_DM_GITHUB', :n_int, IFF(:n_int = 0, 'REMOVED', 'STILL PRESENT'))
      AS t(NO, OBJECT_NAME, REMAINING, RESULT)
    ORDER BY NO
  );
  RETURN TABLE(res);
END;
$$;

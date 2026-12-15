-- =============================================================================
-- Setup 90 - Summary of what the setup built (the checkpoint for 01_setup.sql)
-- =============================================================================
-- Expected result: 8 rows, every RESULT = PASS.
--   1 Domain roles                         4
--   2 SAP bronze rows (4 tables)           219
--   3 External bronze rows (6 tables)      648
--   4 Silver views (Procurement + Risk)    6
--   5 DP_SUPPLIER_MASTER_V1 rows           50
--   6 DP_OPEN_PURCHASE_ORDERS_V1 rows      35
--   7 DP_SUPPLIER_RISK_V1 rows             50
--   8 Legacy VW_SUPPLIER_RISK rows         50
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE WS_DM_WH;

EXECUTE IMMEDIATE $$
DECLARE
  n_roles INTEGER DEFAULT 0;
  res RESULTSET;
BEGIN
  LET rr RESULTSET := (SHOW ROLES LIKE 'WS\\_%');
  LET c CURSOR FOR rr;
  FOR r IN c DO
    IF (r."name" IN ('WS_PROCUREMENT_PROVIDER', 'WS_RISK_PROVIDER', 'WS_FINANCE_CONSUMER', 'WS_DATA_GOVERNOR')) THEN
      n_roles := n_roles + 1;
    END IF;
  END FOR;
  res := (
    WITH x AS (
      SELECT 1 AS NO, 'Domain roles' AS ITEM, 4 AS EXPECTED, :n_roles AS ACTUAL
      UNION ALL SELECT 2, 'SAP bronze rows (4 tables)', 219,
        (SELECT COUNT(*) FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors")
      + (SELECT COUNT(*) FROM S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials")
      + (SELECT COUNT(*) FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders")
      + (SELECT COUNT(*) FROM S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials")
      UNION ALL SELECT 3, 'External bronze rows (6 tables)', 648,
        (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.REGIONS_EXTERNAL)
      + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.TRADE_DATA_EXTERNAL)
      + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.CUSTOMER_CONTRACTS)
      + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.RISK_SCORES_PREDICTIONS)
      + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.SUPPLIER_LINKS_PREDICTIONS)
      + (SELECT COUNT(*) FROM WS_RISK_DB.BRONZE.BOTTLENECKS_PREDICTIONS)
      UNION ALL SELECT 4, 'Silver views (Procurement + Risk)', 6,
        (SELECT COUNT(*) FROM WS_PROCUREMENT_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER')
      + (SELECT COUNT(*) FROM WS_RISK_DB.INFORMATION_SCHEMA.VIEWS WHERE TABLE_SCHEMA = 'SILVER')
      UNION ALL SELECT 5, 'DP_SUPPLIER_MASTER_V1 rows', 50,
        (SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_SUPPLIER_MASTER_V1)
      UNION ALL SELECT 6, 'DP_OPEN_PURCHASE_ORDERS_V1 rows', 35,
        (SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1)
      UNION ALL SELECT 7, 'DP_SUPPLIER_RISK_V1 rows', 50,
        (SELECT COUNT(*) FROM WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1)
      UNION ALL SELECT 8, 'Legacy VW_SUPPLIER_RISK rows', 50,
        (SELECT COUNT(*) FROM WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK)
    )
    SELECT NO, ITEM, EXPECTED, ACTUAL, IFF(ACTUAL = EXPECTED, 'PASS', 'FAIL') AS RESULT
    FROM x ORDER BY NO
  );
  RETURN TABLE(res);
END;
$$;

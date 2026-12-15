-- =============================================================================
-- LAB 3 SOLUTION - Internal Marketplace: Finance consumes three products, then publishes one
-- =============================================================================
-- Prerequisite: Lab 2 done (three listings published) AND Finance's access request for
-- "Open purchase orders (Procurement)" granted by Procurement (Lab 3, steps 2 and 3, in Snowsight).
-- Without that approval, step A fails with "does not exist or not authorized".
--
-- HOW TO RUN: role ACCOUNTADMIN in the editor, Run All. Safe to run again.
-- EXPECTED RESULT (last statement): one row
--   DP_FINANCIAL_EXPOSURE_V1 | PUBLISHED | ORGDATACLOUD$INTERNAL$DP_FINANCIAL_EXPOSURE_V1
-- =============================================================================
USE ROLE ACCOUNTADMIN;
ALTER GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS FETCH;

USE ROLE WS_FINANCE_CONSUMER;
USE SECONDARY ROLES NONE;          -- act only as Finance
USE WAREHOUSE WS_DM_WH;

-- A. Read the three products through their listing addresses (no access to Procurement or Risk databases).
SELECT 'DP_OPEN_PURCHASE_ORDERS_V1' AS PRODUCT, COUNT(*) AS ROWS_VISIBLE
  FROM "ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1".GOLD.DP_OPEN_PURCHASE_ORDERS_V1
UNION ALL SELECT 'DP_SUPPLIER_MASTER_V1', COUNT(*)
  FROM "ORGDATACLOUD$INTERNAL$DP_SUPPLIER_MASTER_V1".GOLD.DP_SUPPLIER_MASTER_V1
UNION ALL SELECT 'DP_SUPPLIER_RISK_V1', COUNT(*)
  FROM "ORGDATACLOUD$INTERNAL$DP_SUPPLIER_RISK_V1".GOLD.DP_SUPPLIER_RISK_V1;

-- B. Build Finance's product as a dynamic table on top of the three products.
--    DYNAMIC_TABLE_REFRESH_BOUNDARY(...) tells Snowflake that each input is another team's
--    product: Finance's table refreshes on its own schedule and does not try to refresh
--    Procurement's or Risk's tables. Snowflake requires it for shared dynamic tables.
CREATE DYNAMIC TABLE IF NOT EXISTS WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1
    TARGET_LAG = '1 day'
    WAREHOUSE = WS_DM_WH
    REFRESH_MODE = FULL
AS
WITH open_orders AS (
    SELECT VENDOR_ID, COUNT(*) AS OPEN_ORDER_COUNT, SUM(OPEN_ORDER_VALUE) AS OPEN_ORDER_VALUE
    FROM DYNAMIC_TABLE_REFRESH_BOUNDARY("ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1".GOLD.DP_OPEN_PURCHASE_ORDERS_V1)
    GROUP BY VENDOR_ID
)
SELECT
    o.VENDOR_ID,
    s.SUPPLIER_NAME,
    s.COUNTRY_CODE,
    r.RISK_CATEGORY,
    r.IS_HIGH_RISK,
    o.OPEN_ORDER_COUNT::NUMBER(18,0)                                         AS OPEN_ORDER_COUNT,
    o.OPEN_ORDER_VALUE::NUMBER(18,2)                                         AS OPEN_ORDER_VALUE,
    ROUND(100 * o.OPEN_ORDER_VALUE / SUM(o.OPEN_ORDER_VALUE) OVER (), 2)::NUMBER(5,2) AS SHARE_OF_OPEN_VALUE_PCT
FROM open_orders o
LEFT JOIN DYNAMIC_TABLE_REFRESH_BOUNDARY("ORGDATACLOUD$INTERNAL$DP_SUPPLIER_MASTER_V1".GOLD.DP_SUPPLIER_MASTER_V1) s
       ON s.VENDOR_ID = o.VENDOR_ID
LEFT JOIN DYNAMIC_TABLE_REFRESH_BOUNDARY("ORGDATACLOUD$INTERNAL$DP_SUPPLIER_RISK_V1".GOLD.DP_SUPPLIER_RISK_V1) r
       ON r.VENDOR_ID = o.VENDOR_ID;

ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 RESUME;
ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 REFRESH;

-- C. The checkpoint: share of open order value with HIGH or CRITICAL suppliers.
SELECT ROUND(100 * SUM(IFF(IS_HIGH_RISK, OPEN_ORDER_VALUE, 0)) / SUM(OPEN_ORDER_VALUE), 2) AS HIGH_RISK_SHARE_PCT,
       SUM(IFF(IS_HIGH_RISK, OPEN_ORDER_VALUE, 0))                                    AS HIGH_RISK_OPEN_VALUE,
       SUM(OPEN_ORDER_VALUE)                                                          AS TOTAL_OPEN_VALUE,
       COUNT_IF(IS_HIGH_RISK)                                                         AS HIGH_RISK_SUPPLIERS
FROM WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1;
-- Expected: 13.33 | 4939484.84 | 37057350.34 | 4

-- D. Make it a data product (the same steps as Lab 1).
CALL WS_GOVERNANCE_DB.STANDARDS.REGISTER_CONTRACT('contracts/dp_financial_exposure_v1.yaml');

ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 SET COMMENT =
  'Open purchase order value per supplier together with the supplier''s risk rating, so that the CFO can see how much of the company''s open commitments sits with high-risk suppliers.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.VENDOR_ID               IS 'SAP vendor number. Primary key.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.SUPPLIER_NAME           IS 'Supplier name, from DP_SUPPLIER_MASTER_V1.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.COUNTRY_CODE            IS 'Three-letter country code of the supplier.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.RISK_CATEGORY           IS 'Risk category from DP_SUPPLIER_RISK_V1.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.IS_HIGH_RISK            IS 'TRUE when the risk category is HIGH or CRITICAL.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.OPEN_ORDER_COUNT        IS 'Number of open purchase orders with the supplier.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.OPEN_ORDER_VALUE        IS 'Total open purchase order value with the supplier.';
COMMENT ON COLUMN WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1.SHARE_OF_OPEN_VALUE_PCT IS 'Supplier''s share of total open order value, in percent.';

ALTER TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'FINANCE',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_FINANCE_CONSUMER';
ALTER TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 SET CONTACT
    STEWARD = WS_GOVERNANCE_DB.STANDARDS.FINANCE_DATA_TEAM;

ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1 SET DATA_METRIC_SCHEDULE = 'TRIGGER_ON_CHANGES';
ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.DUPLICATE_COUNT ON (VENDOR_ID) EXPECTATION VENDOR_ID_UNIQUE (VALUE = 0);
ALTER DYNAMIC TABLE WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.NULL_COUNT ON (RISK_CATEGORY) EXPECTATION EVERY_SUPPLIER_RATED (VALUE = 0);

CALL WS_GOVERNANCE_DB.STANDARDS.CHECK_PRODUCT('DP_FINANCIAL_EXPOSURE_V1');
-- Expected: 10 rows, all PASS.

-- E. Publish it: a consumer becomes a producer.
USE ROLE ACCOUNTADMIN;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/listings/dp_financial_exposure_v1.sql;

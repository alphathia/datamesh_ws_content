-- =============================================================================
-- Setup 60 - GOLD: dynamic tables (candidate data products)
-- =============================================================================
-- A dynamic table stores the result of a query and keeps it up to date by itself:
-- Snowflake refreshes it so that it is never older than its TARGET_LAG.
-- Gold is the only layer consumers can ever reach. Dynamic tables are used because
-- they store their own results, so they can be shared without exposing the silver
-- views or bronze tables underneath them (no REFERENCE_USAGE grants are needed).
--
--   WS_PROCUREMENT_DB.GOLD.DP_SUPPLIER_MASTER_V1       50 rows   owner WS_PROCUREMENT_PROVIDER
--   WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1  35 rows   owner WS_PROCUREMENT_PROVIDER
--   WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1                50 rows   owner WS_RISK_PROVIDER
--
-- These are NOT yet data products: they have no contract, no quality checks and no
-- consumers. Lab 1 adds what is missing.
--
-- TARGET_LAG = '1 day' keeps credit use low: a refresh runs at most once a day, and
-- only does work when the source changed. Setup refreshes each table once at the end.
-- CREATE ... IF NOT EXISTS keeps your Lab 1 work if you run the setup again; RESUME and
-- REFRESH repair a table that was suspended or is out of date.
-- =============================================================================

-- ---------- Procurement -------------------------------------------------------
USE ROLE WS_PROCUREMENT_PROVIDER;
USE WAREHOUSE WS_DM_WH;
USE SCHEMA WS_PROCUREMENT_DB.GOLD;

CREATE DYNAMIC TABLE IF NOT EXISTS DP_SUPPLIER_MASTER_V1
    TARGET_LAG = '1 day'
    WAREHOUSE = WS_DM_WH
    REFRESH_MODE = INCREMENTAL
    COMMENT = 'GOLD candidate (Procurement): one row per SAP supplier.'
AS
SELECT
    s.VENDOR_ID,
    s.SUPPLIER_NAME,
    s.COUNTRY_CODE,
    s.CITY,
    s.SUPPLIER_TIER,
    s.FINANCIAL_HEALTH_SCORE
FROM WS_PROCUREMENT_DB.SILVER.SV_SUPPLIER s;

CREATE DYNAMIC TABLE IF NOT EXISTS DP_OPEN_PURCHASE_ORDERS_V1
    TARGET_LAG = '1 day'
    WAREHOUSE = WS_DM_WH
    REFRESH_MODE = INCREMENTAL
    COMMENT = 'GOLD candidate (Procurement): one row per open SAP purchase order (status OPEN).'
AS
SELECT
    po.PO_ID,
    po.VENDOR_ID,
    po.MATERIAL_ID,
    m.MATERIAL_DESCRIPTION,
    po.ORDER_QUANTITY,
    po.UNIT_PRICE,
    po.ORDER_VALUE                 AS OPEN_ORDER_VALUE,
    po.ORDER_DATE,
    po.DELIVERY_DATE
FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER po
LEFT JOIN WS_PROCUREMENT_DB.SILVER.SV_MATERIAL m
       ON m.MATERIAL_ID = po.MATERIAL_ID
WHERE po.IS_OPEN;

ALTER DYNAMIC TABLE DP_SUPPLIER_MASTER_V1      RESUME;
ALTER DYNAMIC TABLE DP_OPEN_PURCHASE_ORDERS_V1 RESUME;
ALTER DYNAMIC TABLE DP_SUPPLIER_MASTER_V1      REFRESH;
ALTER DYNAMIC TABLE DP_OPEN_PURCHASE_ORDERS_V1 REFRESH;

-- ---------- Risk --------------------------------------------------------------
USE ROLE WS_RISK_PROVIDER;
USE WAREHOUSE WS_DM_WH;
USE SCHEMA WS_RISK_DB.GOLD;

CREATE DYNAMIC TABLE IF NOT EXISTS DP_SUPPLIER_RISK_V1
    TARGET_LAG = '1 day'
    WAREHOUSE = WS_DM_WH
    REFRESH_MODE = INCREMENTAL
    COMMENT = 'GOLD candidate (Risk): one row per SAP supplier with its model risk score and regional risk.'
AS
SELECT
    l.VENDOR_ID,
    l.COUNTRY_CODE,
    s.RISK_SCORE,
    s.RISK_CATEGORY,
    (s.RISK_CATEGORY IN ('HIGH', 'CRITICAL')) AS IS_HIGH_RISK,
    r.REGION_RISK_SCORE,
    s.MODEL_CONFIDENCE,
    s.MODEL_VERSION,
    s.SCORED_AT
FROM WS_RISK_DB.SILVER.SV_SUPPLIER_LOCATION l
LEFT JOIN WS_RISK_DB.SILVER.SV_SUPPLIER_RISK_SCORE s ON s.VENDOR_ID = l.VENDOR_ID
LEFT JOIN WS_RISK_DB.SILVER.SV_REGION_RISK r         ON r.COUNTRY_CODE = l.COUNTRY_CODE;

ALTER DYNAMIC TABLE DP_SUPPLIER_RISK_V1 RESUME;
ALTER DYNAMIC TABLE DP_SUPPLIER_RISK_V1 REFRESH;

USE ROLE ACCOUNTADMIN;

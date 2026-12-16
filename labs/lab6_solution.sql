-- =============================================================================
-- LAB 6 SOLUTION - Self-service: the Material Risk product (reference answer)
-- =============================================================================
-- Cortex Code drafts; you run THIS file. Compare its draft with sections B to D, using
-- labs/lab6_checklist.md.
--
-- HOW TO RUN: role ACCOUNTADMIN in the editor, Run All. Safe to run again.
-- Prerequisite: Labs 1 and 2 complete (supplier risk is published as a listing).
-- EXPECTED RESULT (last statement): 10 rows from CHECK_PRODUCT, all PASS.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
ALTER GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS FETCH;

-- A. Risk pre-approves Procurement on its listing (access already granted, such as
--    Finance's, is kept).
USE ROLE WS_RISK_PROVIDER;
USE SECONDARY ROLES NONE;
USE WAREHOUSE WS_DM_WH;
EXECUTE IMMEDIATE $$
DECLARE
  old_m VARCHAR;
  m VARCHAR;
BEGIN
  DESCRIBE LISTING DP_SUPPLIER_RISK_V1;
  SELECT "manifest_yaml" INTO :old_m FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
  CALL WS_GOVERNANCE_DB.STANDARDS.LISTING_MANIFEST('DP_SUPPLIER_RISK_V1',
       ARRAY_CONSTRUCT('WS_FINANCE_CONSUMER', 'WS_PROCUREMENT_PROVIDER'), FALSE, :old_m);
  SELECT $1 INTO :m FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
  EXECUTE IMMEDIATE 'ALTER LISTING DP_SUPPLIER_RISK_V1 AS ''' || REPLACE(REPLACE(m, '\\', '\\\\'), '''', '''''') || '''';
  RETURN 'Procurement may now read DP_SUPPLIER_RISK_V1 through its listing';
END;
$$;

-- B. The product: a dynamic table owned by Procurement.
--    Own data from silver; supplier risk only through the Risk domain's listing.
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;
USE WAREHOUSE WS_DM_WH;

-- CREATE OR REPLACE on purpose: if Cortex Code created its own version while drafting,
-- this replaces it with the reference version. The quality checks are re-attached in C.
CREATE OR REPLACE DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1
    TARGET_LAG = '1 day'
    WAREHOUSE = WS_DM_WH
    REFRESH_MODE = FULL
AS
WITH risk AS (
    SELECT VENDOR_ID, IS_HIGH_RISK
    FROM DYNAMIC_TABLE_REFRESH_BOUNDARY("ORGDATACLOUD$INTERNAL$DP_SUPPLIER_RISK_V1".GOLD.DP_SUPPLIER_RISK_V1)
)
SELECT
    m.MATERIAL_ID,
    m.MATERIAL_DESCRIPTION,
    m.CRITICALITY_SCORE,
    COUNT(DISTINCT po.VENDOR_ID)::NUMBER(18,0)                                         AS SUPPLIER_COUNT,
    COUNT(DISTINCT IFF(r.IS_HIGH_RISK, po.VENDOR_ID, NULL))::NUMBER(18,0)              AS HIGH_RISK_SUPPLIER_COUNT,
    COALESCE(SUM(IFF(po.IS_OPEN, po.ORDER_VALUE, 0)), 0)::NUMBER(18,2)                 AS OPEN_ORDER_VALUE,
    COALESCE(SUM(IFF(po.IS_OPEN AND r.IS_HIGH_RISK, po.ORDER_VALUE, 0)), 0)::NUMBER(18,2) AS HIGH_RISK_OPEN_VALUE,
    (COALESCE(SUM(IFF(po.IS_OPEN AND r.IS_HIGH_RISK, po.ORDER_VALUE, 0)), 0) > 0)      AS IS_AT_RISK
FROM WS_PROCUREMENT_DB.SILVER.SV_MATERIAL m
JOIN WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER po ON po.MATERIAL_ID = m.MATERIAL_ID
LEFT JOIN risk r ON r.VENDOR_ID = po.VENDOR_ID
GROUP BY m.MATERIAL_ID, m.MATERIAL_DESCRIPTION, m.CRITICALITY_SCORE;

ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 RESUME;
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 REFRESH;

-- C. Make it a data product: contract, metadata, ownership, quality checks (as in Lab 1).
CALL WS_GOVERNANCE_DB.STANDARDS.REGISTER_CONTRACT('contracts/dp_material_risk_v1.yaml');

ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 SET COMMENT =
  'For every SAP material, how much of its open purchase order value sits with high-risk suppliers, so that buyers can see which materials need a second source first.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.MATERIAL_ID              IS 'SAP material number. Primary key.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.MATERIAL_DESCRIPTION     IS 'Material description from the SAP material master.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.CRITICALITY_SCORE        IS 'How critical the material is to production, from the SAP material master.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.SUPPLIER_COUNT           IS 'Number of suppliers with purchase orders for the material.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.HIGH_RISK_SUPPLIER_COUNT IS 'Number of those suppliers rated HIGH or CRITICAL.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.OPEN_ORDER_VALUE         IS 'Total open purchase order value for the material.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.HIGH_RISK_OPEN_VALUE     IS 'Open purchase order value for the material with high-risk suppliers.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1.IS_AT_RISK               IS 'TRUE when open order value sits with at least one high-risk supplier.';

ALTER TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'PROCUREMENT',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_PROCUREMENT_PROVIDER';
ALTER TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 SET CONTACT
    STEWARD = WS_GOVERNANCE_DB.STANDARDS.PROCUREMENT_DATA_TEAM;

ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 SET DATA_METRIC_SCHEDULE = 'TRIGGER_ON_CHANGES';
EXECUTE IMMEDIATE $$
BEGIN
  ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.DUPLICATE_COUNT ON (MATERIAL_ID) EXPECTATION MATERIAL_ID_UNIQUE (VALUE = 0);
EXCEPTION WHEN OTHER THEN NULL;   -- already attached on a rerun
END;
$$;
EXECUTE IMMEDIATE $$
BEGIN
  ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.NULL_COUNT ON (MATERIAL_ID) EXPECTATION MATERIAL_ID_NOT_NULL (VALUE = 0);
EXCEPTION WHEN OTHER THEN NULL;
END;
$$;

-- D. The owner's review against the standard.
CALL WS_GOVERNANCE_DB.STANDARDS.CHECK_PRODUCT('DP_MATERIAL_RISK_V1');
-- Expected: 10 rows, all PASS (C1 reads "status draft": not yet published, by design).

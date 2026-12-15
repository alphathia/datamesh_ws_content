-- =============================================================================
-- Setup 80 - Legacy central BI report: VW_SUPPLIER_RISK
-- =============================================================================
-- Before the mesh, a central BI team built this report directly on the SAP source
-- and the raw risk data. It is kept so the workshop can compare it with the domain
-- data products. It is not a data product: nobody in a domain owns it.
-- Logic carried over unchanged from the sap_ws_202611 workshop; only the location
-- of the external tables differs.
-- Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE VIEW WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK
    COMMENT = 'LEGACY central BI report (pre-mesh). One row per supplier with risk and purchase order totals.'
AS
SELECT
    v.VENDOR_ID,
    v.NAME AS VENDOR_NAME,
    v.COUNTRY_CODE,
    v.TIER,
    r.BASE_RISK_SCORE AS REGION_RISK,
    rs.RISK_SCORE AS GNN_RISK_SCORE,
    rs.RISK_CATEGORY,
    rs.CONFIDENCE,
    COALESCE(po_stats.TOTAL_ORDERS, 0) AS TOTAL_ORDERS,
    COALESCE(po_stats.TOTAL_VALUE, 0) AS TOTAL_ORDER_VALUE
FROM "S4_ZVENDORINFO_DP_DELTA_SHARING_V1"."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors" v
LEFT JOIN WS_RISK_DB.BRONZE.REGIONS_EXTERNAL r ON v.COUNTRY_CODE = r.REGION_CODE
LEFT JOIN WS_RISK_DB.BRONZE.RISK_SCORES_PREDICTIONS rs ON v.VENDOR_ID = rs.NODE_ID AND rs.NODE_TYPE = 'SUPPLIER'
LEFT JOIN (
    SELECT VENDOR_ID, COUNT(*) AS TOTAL_ORDERS, SUM(QUANTITY * UNIT_PRICE) AS TOTAL_VALUE
    FROM "S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1"."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"
    GROUP BY VENDOR_ID
) po_stats ON v.VENDOR_ID = po_stats.VENDOR_ID;

-- =============================================================================
-- Setup 50 - SILVER: domain-private conformed views
-- =============================================================================
-- Silver turns raw source names and types into the domain's own standard:
-- business-friendly column names, fixed-precision numbers, and derived fields
-- such as ORDER_VALUE and IS_OPEN. Silver stays private to the owning domain and is
-- never shared: consumers reach the domain only through gold.
--
-- SAP comparison: silver plays the role of a BW "propagation layer" or a set of
-- consumption CDS views kept inside one team, before anything is released to others.
-- Safe to run again.
-- =============================================================================

-- ---------- Procurement -------------------------------------------------------
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SCHEMA WS_PROCUREMENT_DB.SILVER;

CREATE OR REPLACE VIEW SV_SUPPLIER
    COMMENT = 'SILVER (Procurement-private): conformed SAP vendor master. PHONE is deliberately left out.'
AS
SELECT
    v.VENDOR_ID                                   AS VENDOR_ID,
    v.NAME                                        AS SUPPLIER_NAME,
    v.COUNTRY_CODE                                AS COUNTRY_CODE,
    v.CITY                                        AS CITY,
    v.TIER::NUMBER(2,0)                           AS SUPPLIER_TIER,
    ROUND(v.FINANCIAL_HEALTH_SCORE, 2)::NUMBER(5,2) AS FINANCIAL_HEALTH_SCORE
FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors" v;

CREATE OR REPLACE VIEW SV_MATERIAL
    COMMENT = 'SILVER (Procurement-private): conformed SAP material master.'
AS
SELECT
    m.MATERIAL_ID                                 AS MATERIAL_ID,
    m.DESCRIPTION                                 AS MATERIAL_DESCRIPTION,
    m.MATERIAL_GROUP                              AS MATERIAL_GROUP,
    m.UNIT_OF_MEASURE                             AS UNIT_OF_MEASURE,
    ROUND(m.CRITICALITY_SCORE, 2)::NUMBER(5,2)    AS CRITICALITY_SCORE,
    m.INVENTORY_DAYS::NUMBER(6,0)                 AS INVENTORY_DAYS
FROM S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials" m;

CREATE OR REPLACE VIEW SV_PURCHASE_ORDER
    COMMENT = 'SILVER (Procurement-private): conformed SAP purchase orders with order value and open-order flag.'
AS
SELECT
    po.PO_ID                                          AS PO_ID,
    po.VENDOR_ID                                      AS VENDOR_ID,
    po.MATERIAL_ID                                    AS MATERIAL_ID,
    po.QUANTITY::NUMBER(18,0)                         AS ORDER_QUANTITY,
    ROUND(po.UNIT_PRICE, 2)::NUMBER(18,2)             AS UNIT_PRICE,
    ROUND(po.QUANTITY * po.UNIT_PRICE, 2)::NUMBER(18,2) AS ORDER_VALUE,
    po.ORDER_DATE                                     AS ORDER_DATE,
    po.DELIVERY_DATE                                  AS DELIVERY_DATE,
    po.STATUS                                         AS PO_STATUS,
    (po.STATUS = 'OPEN')                              AS IS_OPEN
FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders" po;

-- ---------- Risk --------------------------------------------------------------
USE ROLE WS_RISK_PROVIDER;
USE SCHEMA WS_RISK_DB.SILVER;

CREATE OR REPLACE VIEW SV_SUPPLIER_RISK_SCORE
    COMMENT = 'SILVER (Risk-private): model risk score per SAP supplier.'
AS
SELECT
    rs.NODE_ID                                    AS VENDOR_ID,
    ROUND(rs.RISK_SCORE, 4)::NUMBER(6,4)          AS RISK_SCORE,
    rs.RISK_CATEGORY                              AS RISK_CATEGORY,
    ROUND(rs.CONFIDENCE, 2)::NUMBER(4,2)          AS MODEL_CONFIDENCE,
    rs.MODEL_VERSION                              AS MODEL_VERSION,
    rs.CALCULATED_AT                              AS SCORED_AT
FROM WS_RISK_DB.BRONZE.RISK_SCORES_PREDICTIONS rs
WHERE rs.NODE_TYPE = 'SUPPLIER';

CREATE OR REPLACE VIEW SV_REGION_RISK
    COMMENT = 'SILVER (Risk-private): regional risk factors by country code.'
AS
SELECT
    r.REGION_CODE                                 AS COUNTRY_CODE,
    r.REGION_NAME                                 AS REGION_NAME,
    ROUND(r.BASE_RISK_SCORE, 2)::NUMBER(4,2)      AS REGION_RISK_SCORE,
    ROUND(r.GEOPOLITICAL_RISK, 2)::NUMBER(4,2)    AS GEOPOLITICAL_RISK,
    ROUND(r.NATURAL_DISASTER_RISK, 2)::NUMBER(4,2) AS NATURAL_DISASTER_RISK
FROM WS_RISK_DB.BRONZE.REGIONS_EXTERNAL r;

CREATE OR REPLACE VIEW SV_SUPPLIER_LOCATION
    COMMENT = 'SILVER (Risk-private): supplier country, read from the SAP BDC vendor master.'
AS
SELECT
    v.VENDOR_ID                                   AS VENDOR_ID,
    v.COUNTRY_CODE                                AS COUNTRY_CODE
FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors" v;

USE ROLE ACCOUNTADMIN;

-- =============================================================================
-- Setup 20 - BRONZE: SAP BDC data product snapshot (databases, schemas, tables)
-- =============================================================================
-- In a customer landscape these four databases are CATALOG-LINKED databases that
-- SAP Business Data Cloud (BDC) shares into Snowflake with BDC Connect (zero copy).
-- A trial account has no BDC connection, so they are recreated here as standard
-- databases with the SAME database, schema and table names as the BDC originals.
-- Schema and table names are lowercase and contain ':' - they must stay in double quotes.
--
-- Bronze rule in this workshop: read-only, used in place, never copied.
-- The tables are owned by ACCOUNTADMIN, which stands in for "SAP BDC, the system of record".
--
-- Adapted from the SAP BDC snapshot of the sap_ws_202611 workshop (same names, same columns).
-- If that workshop is already deployed in this account, these statements change nothing:
-- the databases and tables already exist with the same definitions.
-- Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

CREATE DATABASE IF NOT EXISTS S4_ZVENDORINFO_DP_DELTA_SHARING_V1
    COMMENT = 'SNAPSHOT of SAP BDC data product s4_zvendorinfo_dp (training kit)';
CREATE DATABASE IF NOT EXISTS S4_ZMATERIALS_DP_DELTA_SHARING_V1
    COMMENT = 'SNAPSHOT of SAP BDC data product s4_zmaterials_dp (training kit)';
CREATE DATABASE IF NOT EXISTS S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1
    COMMENT = 'SNAPSHOT of SAP BDC data product s4_zpurchaseorders_dp (training kit)';
CREATE DATABASE IF NOT EXISTS S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1
    COMMENT = 'SNAPSHOT of SAP BDC data product s4_zbillofmaterials_dp (training kit)';

CREATE SCHEMA IF NOT EXISTS S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1";
CREATE SCHEMA IF NOT EXISTS S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1";
CREATE SCHEMA IF NOT EXISTS S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1";
CREATE SCHEMA IF NOT EXISTS S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1";

CREATE TABLE IF NOT EXISTS S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors" (
    VENDOR_ID              VARCHAR NOT NULL,
    NAME                   VARCHAR,
    COUNTRY_CODE           VARCHAR,
    CITY                   VARCHAR,
    PHONE                  VARCHAR,
    TIER                   NUMBER(20,0),
    FINANCIAL_HEALTH_SCORE NUMBER(38,19),
    PRIMARY KEY (VENDOR_ID) RELY
) COMMENT = 'SNAPSHOT of SAP s4custom_vendors (vendor master)';

CREATE TABLE IF NOT EXISTS S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials" (
    MATERIAL_ID       VARCHAR NOT NULL,
    DESCRIPTION       VARCHAR,
    MATERIAL_GROUP    VARCHAR,
    UNIT_OF_MEASURE   VARCHAR,
    CRITICALITY_SCORE NUMBER(38,19),
    INVENTORY_DAYS    NUMBER(20,0),
    PRIMARY KEY (MATERIAL_ID) RELY
) COMMENT = 'SNAPSHOT of SAP s4custom_materials (material master)';

CREATE TABLE IF NOT EXISTS S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders" (
    PO_ID         VARCHAR NOT NULL,
    VENDOR_ID     VARCHAR,
    MATERIAL_ID   VARCHAR,
    QUANTITY      NUMBER(20,0),
    UNIT_PRICE    NUMBER(38,19),
    ORDER_DATE    DATE,
    DELIVERY_DATE DATE,
    STATUS        VARCHAR,
    PRIMARY KEY (PO_ID) RELY
) COMMENT = 'SNAPSHOT of SAP s4custom_purchase_orders';

CREATE TABLE IF NOT EXISTS S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials" (
    BOM_ID             VARCHAR NOT NULL,
    PARENT_MATERIAL_ID VARCHAR,
    CHILD_MATERIAL_ID  VARCHAR,
    QUANTITY_PER_UNIT  NUMBER(38,19),
    PRIMARY KEY (BOM_ID) RELY
) COMMENT = 'SNAPSHOT of SAP s4custom_billofmaterials';

-- Dynamic tables owned by the domain roles read these tables. Change tracking lets
-- them detect changes; only the table owner can switch it on, so it is done here.
ALTER TABLE S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors"                    SET CHANGE_TRACKING = TRUE;
ALTER TABLE S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials"                    SET CHANGE_TRACKING = TRUE;
ALTER TABLE S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"    SET CHANGE_TRACKING = TRUE;
ALTER TABLE S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials"  SET CHANGE_TRACKING = TRUE;

-- Access boundary on bronze:
--   Procurement reads all four SAP data products (it is the source-aligned owner).
--   Risk reads only the vendor master (it needs each supplier's country).
--   Finance and the governor get nothing on bronze.
GRANT USAGE ON DATABASE S4_ZVENDORINFO_DP_DELTA_SHARING_V1      TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON DATABASE S4_ZMATERIALS_DP_DELTA_SHARING_V1       TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON DATABASE S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1  TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON DATABASE S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1 TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON SCHEMA S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"           TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON SCHEMA S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"             TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON SCHEMA S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"   TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON SCHEMA S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1" TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors"                   TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials"                   TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"   TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT SELECT ON TABLE S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials" TO ROLE WS_PROCUREMENT_PROVIDER;

GRANT USAGE  ON DATABASE S4_ZVENDORINFO_DP_DELTA_SHARING_V1                                   TO ROLE WS_RISK_PROVIDER;
GRANT USAGE  ON SCHEMA   S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"        TO ROLE WS_RISK_PROVIDER;
GRANT SELECT ON TABLE    S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors" TO ROLE WS_RISK_PROVIDER;

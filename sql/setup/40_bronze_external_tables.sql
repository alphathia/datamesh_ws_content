-- =============================================================================
-- Setup 40 - BRONZE: raw external risk data, owned by the Risk domain
-- =============================================================================
-- The Risk team buys in or computes data that SAP does not hold: trade records
-- (bills of lading), regional risk factors, supplier contracts, and risk scores
-- produced by a graph neural network model (precomputed; the model itself is not
-- part of this workshop). They land, unchanged, in WS_RISK_DB.BRONZE.
--
-- Table definitions adapted from the sap_ws_202611 workshop (same columns and types).
-- Safe to run again.
-- =============================================================================
USE ROLE WS_RISK_PROVIDER;
USE SCHEMA WS_RISK_DB.BRONZE;

CREATE FILE FORMAT IF NOT EXISTS CSV_FORMAT
    TYPE = 'CSV'
    FIELD_DELIMITER = ','
    SKIP_HEADER = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    NULL_IF = ('NULL', 'null', '')
    EMPTY_FIELD_AS_NULL = TRUE;

CREATE TABLE IF NOT EXISTS TRADE_DATA_EXTERNAL (
    BOL_ID              VARCHAR(20)  NOT NULL,
    SHIPPER_NAME        VARCHAR(255) NOT NULL,
    SHIPPER_COUNTRY     VARCHAR(3),
    CONSIGNEE_NAME      VARCHAR(255) NOT NULL,
    CONSIGNEE_COUNTRY   VARCHAR(3),
    HS_CODE             VARCHAR(10)  NOT NULL,
    HS_DESCRIPTION      VARCHAR(255),
    SHIP_DATE           DATE NOT NULL,
    WEIGHT_KG           FLOAT,
    VALUE_USD           FLOAT,
    PORT_OF_ORIGIN      VARCHAR(100),
    PORT_OF_DESTINATION VARCHAR(100),
    CREATED_AT          TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (BOL_ID)
) COMMENT = 'External trade data - bills of lading (raw, as received)';

CREATE TABLE IF NOT EXISTS REGIONS_EXTERNAL (
    REGION_CODE           VARCHAR(3)   NOT NULL,
    REGION_NAME           VARCHAR(100) NOT NULL,
    BASE_RISK_SCORE       FLOAT DEFAULT 0,
    GEOPOLITICAL_RISK     FLOAT DEFAULT 0,
    NATURAL_DISASTER_RISK FLOAT DEFAULT 0,
    INFRASTRUCTURE_SCORE  FLOAT DEFAULT 0.5,
    UPDATED_AT            TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (REGION_CODE)
) COMMENT = 'External geographic region risk factors (raw, as received)';

CREATE TABLE IF NOT EXISTS CUSTOMER_CONTRACTS (
    CONTRACT_ID      VARCHAR,
    CONTRACT_TITLE   VARCHAR,
    SUPPLIER_NAME    VARCHAR,
    BUYER_NAME       VARCHAR,
    SUPPLIER_COUNTRY VARCHAR,
    BUYER_COUNTRY    VARCHAR,
    MATERIAL_TYPE    VARCHAR,
    CONTRACT_DATE    DATE,
    ANNUAL_VALUE_USD NUMBER(18,2),
    CONTRACT_TEXT    VARCHAR,
    CREATED_AT       DATE
) COMMENT = 'Supply chain contracts (raw text, as received)';

CREATE TABLE IF NOT EXISTS RISK_SCORES_PREDICTIONS (
    SCORE_ID             NUMBER(38,0) NOT NULL AUTOINCREMENT START 1 INCREMENT 1 NOORDER,
    NODE_ID              VARCHAR(50) NOT NULL,
    NODE_TYPE            VARCHAR(20) NOT NULL,
    RISK_SCORE           FLOAT NOT NULL,
    RISK_CATEGORY        VARCHAR(20),
    CONFIDENCE           FLOAT,
    EMBEDDING            ARRAY,
    CONTRIBUTING_FACTORS VARIANT,
    MODEL_VERSION        VARCHAR(50),
    CALCULATED_AT        TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (SCORE_ID)
) COMMENT = 'Risk scores per supplier and part, precomputed by a graph neural network model';

CREATE TABLE IF NOT EXISTS SUPPLIER_LINKS_PREDICTIONS (
    LINK_ID           NUMBER(10,0) NOT NULL AUTOINCREMENT START 100000 INCREMENT 1 NOORDER,
    SOURCE_NODE_ID    VARCHAR,
    SOURCE_NODE_TYPE  VARCHAR,
    TARGET_NODE_ID    VARCHAR,
    TARGET_NODE_TYPE  VARCHAR,
    LINK_TYPE         VARCHAR,
    PROBABILITY       NUMBER(11,10),
    EVIDENCE_STRENGTH VARCHAR,
    SUPPORTING_DATA   VARCHAR,
    MODEL_VERSION     VARCHAR,
    PREDICTED_AT      VARCHAR,
    PRIMARY KEY (LINK_ID)
) COMMENT = 'Predicted hidden supplier relationships (precomputed)';

CREATE TABLE IF NOT EXISTS BOTTLENECKS_PREDICTIONS (
    BOTTLENECK_ID     NUMBER(38,0) NOT NULL AUTOINCREMENT START 1 INCREMENT 1 NOORDER,
    NODE_ID           VARCHAR(50) NOT NULL,
    NODE_TYPE         VARCHAR(20) NOT NULL,
    DEPENDENT_COUNT   NUMBER(38,0) NOT NULL,
    DEPENDENT_NODES   ARRAY,
    IMPACT_SCORE      FLOAT NOT NULL,
    DESCRIPTION       VARCHAR(500),
    MITIGATION_STATUS VARCHAR(20) DEFAULT 'UNMITIGATED',
    IDENTIFIED_AT     TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (BOTTLENECK_ID)
) COMMENT = 'Single points of failure in the supply chain (precomputed)';

-- Dynamic tables read the risk scores and regions; change tracking lets them detect changes.
ALTER TABLE RISK_SCORES_PREDICTIONS SET CHANGE_TRACKING = TRUE;
ALTER TABLE REGIONS_EXTERNAL        SET CHANGE_TRACKING = TRUE;

USE ROLE ACCOUNTADMIN;

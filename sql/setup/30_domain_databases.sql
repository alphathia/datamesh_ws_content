-- =============================================================================
-- Setup 30 - Domain databases and their medallion schemas
-- =============================================================================
-- There is no central data warehouse in a mesh: each domain owns its own database
-- and its own layers. The owning role holds OWNERSHIP of the database, so the
-- domain - not a central team - decides what is built and who may see it.
--
--   WS_PROCUREMENT_DB   SILVER, GOLD           owner WS_PROCUREMENT_PROVIDER
--   WS_RISK_DB          BRONZE, SILVER, GOLD   owner WS_RISK_PROVIDER
--                       (BRONZE holds the raw external risk data the Risk team buys in)
--   WS_FINANCE_DB       SILVER, GOLD           owner WS_FINANCE_CONSUMER (empty until Lab 3)
--   WS_GOVERNANCE_DB    STANDARDS              owner WS_DATA_GOVERNOR
--   WS_LEGACY_BI_DB     REPORTING              owner ACCOUNTADMIN: the old central BI layer
--                                              that existed before the mesh
--
-- Layers:
--   BRONZE  raw data, read-only, never copied (the SAP BDC databases + raw external data)
--   SILVER  domain-private, conformed views; never shared
--   GOLD    dynamic tables; the only layer that consumers can ever reach
-- Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

CREATE DATABASE IF NOT EXISTS WS_PROCUREMENT_DB
    COMMENT = 'Procurement domain. Owner: WS_PROCUREMENT_PROVIDER. Source-aligned on SAP BDC purchasing data.';
CREATE DATABASE IF NOT EXISTS WS_RISK_DB
    COMMENT = 'Supplier Risk domain. Owner: WS_RISK_PROVIDER. External risk signals and supplier risk scoring.';
CREATE DATABASE IF NOT EXISTS WS_FINANCE_DB
    COMMENT = 'Finance domain. Owner: WS_FINANCE_CONSUMER. Consumes Procurement and Risk products (Lab 3).';
CREATE DATABASE IF NOT EXISTS WS_GOVERNANCE_DB
    COMMENT = 'Federated governance. Owner: WS_DATA_GOVERNOR. Shared standards, tags and quality checks.';
CREATE DATABASE IF NOT EXISTS WS_LEGACY_BI_DB
    COMMENT = 'Legacy central BI reporting layer that existed before the data mesh. Owner: ACCOUNTADMIN.';

-- New databases come with an empty PUBLIC schema owned by ACCOUNTADMIN; remove it
-- so every schema in a domain database belongs to the domain.
DROP SCHEMA IF EXISTS WS_PROCUREMENT_DB.PUBLIC;
DROP SCHEMA IF EXISTS WS_RISK_DB.PUBLIC;
DROP SCHEMA IF EXISTS WS_FINANCE_DB.PUBLIC;
DROP SCHEMA IF EXISTS WS_GOVERNANCE_DB.PUBLIC;
DROP SCHEMA IF EXISTS WS_LEGACY_BI_DB.PUBLIC;

GRANT OWNERSHIP ON DATABASE WS_PROCUREMENT_DB TO ROLE WS_PROCUREMENT_PROVIDER COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE WS_RISK_DB        TO ROLE WS_RISK_PROVIDER        COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE WS_FINANCE_DB     TO ROLE WS_FINANCE_CONSUMER     COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE WS_GOVERNANCE_DB  TO ROLE WS_DATA_GOVERNOR        COPY CURRENT GRANTS;

CREATE SCHEMA IF NOT EXISTS WS_LEGACY_BI_DB.REPORTING
    COMMENT = 'Reports built by the former central BI team directly on source data';

-- Schemas are created here and then handed to the domain role, so each domain owns
-- its schemas. Granting ownership again on every run also repairs a schema whose
-- owning role was dropped and re-created.
CREATE SCHEMA IF NOT EXISTS WS_PROCUREMENT_DB.SILVER
    COMMENT = 'SILVER: Procurement-private conformed views over SAP BDC data. Never shared.';
CREATE SCHEMA IF NOT EXISTS WS_PROCUREMENT_DB.GOLD
    COMMENT = 'GOLD: dynamic tables that are candidates for Procurement data products.';
CREATE SCHEMA IF NOT EXISTS WS_RISK_DB.BRONZE
    COMMENT = 'BRONZE: raw external risk data (trade, regions, contracts) and precomputed risk scores. Read-only.';
CREATE SCHEMA IF NOT EXISTS WS_RISK_DB.SILVER
    COMMENT = 'SILVER: Risk-private conformed views. Never shared.';
CREATE SCHEMA IF NOT EXISTS WS_RISK_DB.GOLD
    COMMENT = 'GOLD: dynamic tables that are candidates for Risk data products.';
CREATE SCHEMA IF NOT EXISTS WS_FINANCE_DB.SILVER
    COMMENT = 'SILVER: Finance-private working views. Empty until Lab 3.';
CREATE SCHEMA IF NOT EXISTS WS_FINANCE_DB.GOLD
    COMMENT = 'GOLD: Finance data products. DP_FINANCIAL_EXPOSURE_V1 is built here in Lab 3.';
CREATE SCHEMA IF NOT EXISTS WS_GOVERNANCE_DB.STANDARDS
    COMMENT = 'Enterprise standards every domain follows: tags, contract template, quality checks.';

GRANT OWNERSHIP ON SCHEMA WS_PROCUREMENT_DB.SILVER   TO ROLE WS_PROCUREMENT_PROVIDER COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_PROCUREMENT_DB.GOLD     TO ROLE WS_PROCUREMENT_PROVIDER COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_RISK_DB.BRONZE          TO ROLE WS_RISK_PROVIDER        COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_RISK_DB.SILVER          TO ROLE WS_RISK_PROVIDER        COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_RISK_DB.GOLD            TO ROLE WS_RISK_PROVIDER        COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_FINANCE_DB.SILVER       TO ROLE WS_FINANCE_CONSUMER     COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_FINANCE_DB.GOLD         TO ROLE WS_FINANCE_CONSUMER     COPY CURRENT GRANTS;
GRANT OWNERSHIP ON SCHEMA WS_GOVERNANCE_DB.STANDARDS TO ROLE WS_DATA_GOVERNOR        COPY CURRENT GRANTS;

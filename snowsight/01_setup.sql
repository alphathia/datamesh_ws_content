-- =============================================================================
-- PRE-WORK STEP 5 - Workshop setup: one run builds everything you need for the labs
-- =============================================================================
-- HOW TO RUN: open this file in your Git workspace (datamesh_ws), set the role to
-- ACCOUNTADMIN, click Run All. Takes about 2 to 3 minutes. Safe to run again: a second
-- run repairs anything missing and keeps the work you did in the labs.
--
-- WHAT IT BUILDS (the scripts are in sql/setup/, run in this order)
--   10  Warehouse WS_DM_WH and the four domain roles
--   20  BRONZE: the four SAP BDC data product snapshot databases (S4_Z*_DP_DELTA_SHARING_V1)
--   21  BRONZE: load the SAP snapshot (219 rows)
--   30  Domain databases with their medallion schemas
--   40  BRONZE: raw external risk data tables in the Risk domain
--   41  BRONZE: load the external data (648 rows)
--   50  SILVER: domain-private views
--   60  GOLD: dynamic tables, the candidate data products
--   70  Governance tags on every domain database
--   75  Governance standards library: quality check, contacts, contract registry
--   78  Sharing privileges: each domain may publish its own products (Labs 2 and 3)
--   80  Legacy central BI report VW_SUPPLIER_RISK
--   90  Summary (the checkpoint below)
-- It creates no listings and no shares; you publish data products yourself in Labs 2 and 3.
--
-- CHECKPOINT (expected result of the LAST statement): 9 rows, every RESULT = PASS
--   1 Domain roles                         4
--   2 SAP bronze rows (4 tables)           219
--   3 External bronze rows (6 tables)      648
--   4 Silver views (Procurement + Risk)    6
--   5 DP_SUPPLIER_MASTER_V1 rows           50
--   6 DP_OPEN_PURCHASE_ORDERS_V1 rows      35
--   7 DP_SUPPLIER_RISK_V1 rows             50
--   8 Legacy VW_SUPPLIER_RISK rows         50
--   9 Governance standards library objects 8
--
-- Snowflake term: EXECUTE IMMEDIATE FROM runs a SQL file stored in the Git repository,
-- so you do not have to open each file yourself.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
ALTER GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS FETCH;

EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/10_warehouse_and_roles.sql;

-- Data files cannot be loaded straight from a Git repository, so they are copied to a stage first.
COPY FILES INTO @WS_DM_KIT.PUBLIC.KIT_FILES/sap/
    FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/data/sap/;
COPY FILES INTO @WS_DM_KIT.PUBLIC.KIT_FILES/external/
    FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/data/external/;

EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/20_bronze_sap_tables.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/21_bronze_sap_load.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/30_domain_databases.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/40_bronze_external_tables.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/41_bronze_external_load.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/50_silver_views.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/60_gold_dynamic_tables.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/70_governance_tags.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/75_quality_library.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/78_sharing_privileges.sql;
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/80_legacy_report_view.sql;

-- CHECKPOINT
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/setup/90_setup_summary.sql;

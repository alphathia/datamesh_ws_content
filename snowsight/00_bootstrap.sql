-- =============================================================================
-- STEP 1 - Bootstrap: connect your Snowflake account to the workshop repository
-- =============================================================================
-- This is the ONLY file you copy and paste by hand. Every other file you open
-- from your Git workspace.
--
-- HOW TO RUN
--   1. In a browser tab, open
--      https://raw.githubusercontent.com/alphathia/datamesh_ws_content/main/snowsight/00_bootstrap.sql
--      Press Ctrl/Cmd + A (select all), then Ctrl/Cmd + C (copy).
--   2. In Snowsight: Projects > Workspaces (left navigation) > My Workspace > + Add new > SQL File.
--      Paste, set the role to ACCOUNTADMIN, then click Run All.
--
-- WHAT IT CREATES (all removed again by snowsight/99_remove_setup.sql)
--   API integration WS_DM_GITHUB            lets Snowflake read the public GitHub repository
--   Database WS_DM_KIT                      holds the repository clone and a file stage
--   Git repository WS_DM_KIT.PUBLIC.DATAMESH_WS
--   Stage WS_DM_KIT.PUBLIC.KIT_FILES        staging area for the data files before loading
--
-- CHECKPOINT (expected result of the LAST statement):
--   4 rows: data/sap/s4custom_billofmaterials.csv, s4custom_materials.csv,
--           s4custom_purchase_orders.csv, s4custom_vendors.csv
--
-- Safe to run again: it fetches the latest version of the repository.
-- Snowflake terms:
--   API integration  - an account-level object that allows Snowflake to call an outside
--                      service, here GitHub (read only).
--   Git repository   - a read-only copy of a GitHub repository inside Snowflake.
--   Stage            - a folder for files inside Snowflake, used to load data.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

CREATE API INTEGRATION IF NOT EXISTS WS_DM_GITHUB
    API_PROVIDER = git_https_api
    API_ALLOWED_PREFIXES = ('https://github.com/alphathia/')
    ENABLED = TRUE
    COMMENT = 'Data Mesh workshop (Part 1) - read access to the public workshop repository';

CREATE DATABASE IF NOT EXISTS WS_DM_KIT
    COMMENT = 'Data Mesh workshop (Part 1) - repository clone and file staging. Not part of the mesh.';

CREATE GIT REPOSITORY IF NOT EXISTS WS_DM_KIT.PUBLIC.DATAMESH_WS
    API_INTEGRATION = WS_DM_GITHUB
    ORIGIN = 'https://github.com/alphathia/datamesh_ws_content.git'
    COMMENT = 'Data Mesh workshop (Part 1) participant repository';

ALTER GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS FETCH;

CREATE STAGE IF NOT EXISTS WS_DM_KIT.PUBLIC.KIT_FILES
    COMMENT = 'Data files copied from the Git repository before loading';

-- CHECKPOINT: expect exactly 4 CSV files.
LIST @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/data/sap/;

-- =============================================================================
-- LAB 2 SOLUTION - Internal Sharing: publish the three provider products
-- =============================================================================
-- Publishes (or, if you already created them, updates) the three organisational listings,
-- with all listing text generated from the registered data contracts:
--   DP_OPEN_PURCHASE_ORDERS_V1  Procurement  discoverable; access only on request (Lab 3)
--   DP_SUPPLIER_MASTER_V1       Procurement  discoverable; Finance pre-approved
--   DP_SUPPLIER_RISK_V1         Risk         discoverable; Finance pre-approved
--
-- HOW TO RUN: at the end of Lab 2, role ACCOUNTADMIN in the editor, Run All. Safe to run
-- again, and safe after you built the open-orders listing in the Snowsight form.
-- Prerequisite: Lab 1 complete (the three contracts are registered).
--
-- EXPECTED RESULT (last statement): 3 rows, every STATE = PUBLISHED.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
ALTER GIT REPOSITORY WS_DM_KIT.PUBLIC.DATAMESH_WS FETCH;

EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/listings/dp_open_purchase_orders_v1.sql;
USE ROLE ACCOUNTADMIN;   -- each listing script ends in its owner's role
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/listings/dp_supplier_master_v1.sql;
USE ROLE ACCOUNTADMIN;   -- each listing script ends in its owner's role
EXECUTE IMMEDIATE FROM @WS_DM_KIT.PUBLIC.DATAMESH_WS/branches/main/sql/listings/dp_supplier_risk_v1.sql;

USE ROLE ACCOUNTADMIN;
SHOW LISTINGS LIKE 'DP\\_%';
SELECT "name" AS LISTING, "title" AS TITLE, "state" AS STATE, "owner" AS OWNER_ROLE,
       'ORGDATACLOUD$INTERNAL$' || "name" AS LISTING_ADDRESS
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "name" IN ('DP_OPEN_PURCHASE_ORDERS_V1', 'DP_SUPPLIER_MASTER_V1', 'DP_SUPPLIER_RISK_V1')
ORDER BY 1;

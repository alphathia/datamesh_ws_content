-- =============================================================================
-- LAB 5 SOLUTION - Federated Governance with Horizon Catalog
-- =============================================================================
-- Standards central, ownership local: the governance team sees metadata, quality and
-- usage across all domains, but no data; access stays the owner's decision.
--
-- HOW TO RUN: role ACCOUNTADMIN in the editor, Run All. Safe to run again.
-- Prerequisite: Labs 1 to 3 complete. Changes made: two metadata-only roles for the
-- governor (step 0) and a temporary grant that is revoked again (step 4).
-- Note: ACCOUNT_USAGE views (steps 2a and 2b) can lag by up to about 3 hours.
-- =============================================================================

-- 0. The platform gives the governance team a metadata-only view of the account.
--    GOVERNANCE_VIEWER: who accessed what, tags, policies. OBJECT_VIEWER: object metadata.
--    Neither role can read a single row of business data.
USE ROLE ACCOUNTADMIN;
GRANT DATABASE ROLE SNOWFLAKE.GOVERNANCE_VIEWER TO ROLE WS_DATA_GOVERNOR;
GRANT DATABASE ROLE SNOWFLAKE.OBJECT_VIEWER     TO ROLE WS_DATA_GOVERNOR;

-- 1. Lineage: from Finance's number back to the SAP source (also in Snowsight:
--    Catalog > Explorer > WS_FINANCE_DB > GOLD > DP_FINANCIAL_EXPOSURE_V1 > Lineage).
USE WAREHOUSE WS_DM_WH;
SELECT DISTANCE,
       SOURCE_OBJECT_DATABASE || '.' || SOURCE_OBJECT_SCHEMA || '.' || SOURCE_OBJECT_NAME AS UPSTREAM_OBJECT,
       SOURCE_OBJECT_DOMAIN AS UPSTREAM_TYPE,
       TARGET_OBJECT_DATABASE || '.' || TARGET_OBJECT_SCHEMA || '.' || TARGET_OBJECT_NAME AS FEEDS
FROM TABLE(SNOWFLAKE.CORE.GET_LINEAGE('WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1', 'TABLE', 'UPSTREAM', 3))
ORDER BY DISTANCE, UPSTREAM_OBJECT;
-- Expected: distance 1 = the three listing addresses (ORGDATACLOUD$INTERNAL$...),
-- distance 2 = the silver views of Procurement and Risk, distance 3 = the SAP snapshot
-- tables (S4_Z*) and the raw external risk data.

-- 2. The governance team at work, with its own role and secondary roles off.
USE ROLE WS_DATA_GOVERNOR;
USE SECONDARY ROLES NONE;
USE WAREHOUSE WS_DM_WH;

-- 2a. Who uses which product (role, not just user).
SELECT obj.value:"objectName"::VARCHAR AS PRODUCT, q.ROLE_NAME, COUNT(*) AS QUERIES, MAX(ah.QUERY_START_TIME) AS LAST_USED
FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah
JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY q ON q.QUERY_ID = ah.QUERY_ID,
     LATERAL FLATTEN(ah.BASE_OBJECTS_ACCESSED) obj
WHERE obj.value:"objectName"::VARCHAR ILIKE '%.GOLD.DP\\_%'
  AND q.ROLE_NAME LIKE 'WS\\_%'
GROUP BY 1, 2
ORDER BY 1, 2;
-- Expected: among others, WS_FINANCE_CONSUMER on the three provider products (read
-- through their listings) and WS_DATA_GOVERNOR on DP_FINANCIAL_EXPOSURE_V1.

-- 2b. Is every product owned? The ownership tags, across all domains.
SELECT OBJECT_DATABASE || '.' || OBJECT_SCHEMA || '.' || OBJECT_NAME AS PRODUCT,
       MAX(IFF(TAG_NAME = 'DOMAIN', TAG_VALUE, NULL))     AS DOMAIN,
       MAX(IFF(TAG_NAME = 'DATA_OWNER', TAG_VALUE, NULL)) AS DATA_OWNER
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE TAG_DATABASE = 'WS_GOVERNANCE_DB' AND OBJECT_NAME LIKE 'DP\\_%' AND OBJECT_DELETED IS NULL
GROUP BY 1 ORDER BY 1;

-- 2c. Do the products meet their contracts? The registry and the latest quality results.
SELECT c.PRODUCT_NAME, c.PRODUCT_VERSION, c.STATUS,
       COUNT(r.METRIC_NAME) AS QUALITY_RESULTS,
       COUNT_IF(r.METRIC_NAME = 'PAST_DUE_COUNT' AND r.VALUE > 0) AS WARNINGS
FROM WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS c
LEFT JOIN (
    SELECT TABLE_NAME, METRIC_NAME, VALUE
    FROM SNOWFLAKE.LOCAL.DATA_QUALITY_MONITORING_RESULTS
    QUALIFY ROW_NUMBER() OVER (PARTITION BY TABLE_DATABASE, TABLE_NAME, METRIC_NAME, ARGUMENT_NAMES::VARCHAR
                               ORDER BY MEASUREMENT_TIME DESC) = 1
) r ON r.TABLE_NAME = c.PRODUCT_NAME
GROUP BY 1, 2, 3 ORDER BY 1;
-- Expected: every registered product; DP_OPEN_PURCHASE_ORDERS_V1 shows 1 warning
-- (the overdue open orders from Lab 1).

-- 3. ...but the governance team cannot read the data itself.
--    Expected error: Database 'WS_RISK_DB' does not exist or not authorized.
-- SELECT COUNT(*) FROM WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1;

-- 4. Access is the owner's decision, and it is reversible.
--    4a. Risk grants the governor temporary read access (for an audit, say).
USE ROLE WS_RISK_PROVIDER;
USE SECONDARY ROLES NONE;
GRANT USAGE ON DATABASE WS_RISK_DB TO ROLE WS_DATA_GOVERNOR;
GRANT USAGE ON SCHEMA WS_RISK_DB.GOLD TO ROLE WS_DATA_GOVERNOR;
GRANT SELECT ON DYNAMIC TABLE WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1 TO ROLE WS_DATA_GOVERNOR;

USE ROLE WS_DATA_GOVERNOR;
USE SECONDARY ROLES NONE;
SELECT COUNT(*) AS ROWS_DURING_AUDIT FROM WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1;   -- Expected: 50

--    4b. The audit is over: Risk revokes it.
USE ROLE WS_RISK_PROVIDER;
USE SECONDARY ROLES NONE;
REVOKE SELECT ON DYNAMIC TABLE WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1 FROM ROLE WS_DATA_GOVERNOR;
REVOKE USAGE ON SCHEMA WS_RISK_DB.GOLD FROM ROLE WS_DATA_GOVERNOR;
REVOKE USAGE ON DATABASE WS_RISK_DB FROM ROLE WS_DATA_GOVERNOR;

USE ROLE WS_DATA_GOVERNOR;
USE SECONDARY ROLES NONE;
SHOW GRANTS TO ROLE WS_DATA_GOVERNOR;
SELECT COUNT(*) AS GRANTS_ON_WS_RISK_DB FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) WHERE "name" LIKE 'WS_RISK_DB%';
-- Expected: 0. Run the query from step 3 again: it fails with the same error as before.

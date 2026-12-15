-- =============================================================================
-- Listing: DP_OPEN_PURCHASE_ORDERS_V1  (owner WS_PROCUREMENT_PROVIDER)
-- =============================================================================
-- Lab 2 builds this listing in the Snowsight form; this script is the solution and catch-up.
-- Access: Discoverable by everyone; nobody has access until they request it and Procurement approves.
-- The listing text is generated from the registered data contract by the governance
-- procedure LISTING_MANIFEST, so nothing is retyped.
--
-- Snowflake terms:
--   Share   - a named package of objects (here one dynamic table) that can be given to
--             other teams without copying the data.
--   Organisational listing - a share published in the Internal Marketplace, with a
--             description, contacts and rules for who can discover and who can access it.
--
-- HOW TO RUN: role ACCOUNTADMIN in the editor, Run All. Safe to run again: it updates
-- the listing instead of failing. Expected last result: one row reading
--   DP_OPEN_PURCHASE_ORDERS_V1 | PUBLISHED | ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1
-- =============================================================================
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;
USE WAREHOUSE WS_DM_WH;

-- 1. The share: what is packaged (only the gold dynamic table; silver and bronze stay private).
CREATE SHARE IF NOT EXISTS DP_OPEN_PURCHASE_ORDERS_V1_SHARE
    COMMENT = 'Share behind the DP_OPEN_PURCHASE_ORDERS_V1 data product';
GRANT USAGE ON DATABASE WS_PROCUREMENT_DB TO SHARE DP_OPEN_PURCHASE_ORDERS_V1_SHARE;
GRANT USAGE ON SCHEMA WS_PROCUREMENT_DB.GOLD TO SHARE DP_OPEN_PURCHASE_ORDERS_V1_SHARE;
GRANT SELECT ON DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 TO SHARE DP_OPEN_PURCHASE_ORDERS_V1_SHARE;

-- 2. The listing text, generated from the contract (have a look before it is published).
CALL WS_GOVERNANCE_DB.STANDARDS.LISTING_MANIFEST('DP_OPEN_PURCHASE_ORDERS_V1', ARRAY_CONSTRUCT(), TRUE);

-- 3. Publish the listing (or update it if it already exists).
EXECUTE IMMEDIATE $$
DECLARE
  m VARCHAR;
  old_m VARCHAR DEFAULT NULL;
  n INTEGER DEFAULT 0;
  st VARCHAR;
  res RESULTSET;
BEGIN
  -- Does the listing exist already? Then keep the access it has granted (approved requests).
  LET r RESULTSET := (SHOW LISTINGS LIKE 'DP_OPEN_PURCHASE_ORDERS_V1');
  LET c CURSOR FOR r;
  FOR x IN c DO n := n + 1; END FOR;
  IF (n > 0) THEN
    DESCRIBE LISTING DP_OPEN_PURCHASE_ORDERS_V1;
    SELECT "manifest_yaml" INTO :old_m FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
  END IF;
  CALL WS_GOVERNANCE_DB.STANDARDS.LISTING_MANIFEST('DP_OPEN_PURCHASE_ORDERS_V1', ARRAY_CONSTRUCT(), TRUE, :old_m);
  SELECT $1 INTO :m FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
  m := '''' || REPLACE(REPLACE(m, '\\', '\\\\'), '''', '''''') || '''';
  IF (n = 0) THEN
    EXECUTE IMMEDIATE 'CREATE ORGANIZATION LISTING DP_OPEN_PURCHASE_ORDERS_V1 SHARE DP_OPEN_PURCHASE_ORDERS_V1_SHARE AS ' || m || ' PUBLISH = TRUE';
  ELSE
    EXECUTE IMMEDIATE 'ALTER LISTING DP_OPEN_PURCHASE_ORDERS_V1 AS ' || m;
    BEGIN
      EXECUTE IMMEDIATE 'ALTER LISTING DP_OPEN_PURCHASE_ORDERS_V1 PUBLISH';
    EXCEPTION WHEN OTHER THEN NULL;   -- already published
    END;
  END IF;
  LET r2 RESULTSET := (SHOW LISTINGS LIKE 'DP_OPEN_PURCHASE_ORDERS_V1');
  LET c2 CURSOR FOR r2;
  FOR x IN c2 DO st := x."state"; END FOR;
  res := (SELECT 'DP_OPEN_PURCHASE_ORDERS_V1' AS LISTING, :st AS STATE, 'ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1' AS LISTING_ADDRESS);
  RETURN TABLE(res);
END;
$$;

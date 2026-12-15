-- =============================================================================
-- Teardown - remove everything the workshop built (except the Git connection)
-- =============================================================================
-- Called by snowsight/99_remove_setup.sql, which then removes the Git repository
-- database WS_DM_KIT and the API integration WS_DM_GITHUB and prints the result.
--
-- The four SAP BDC snapshot databases (S4_Z*_DP_DELTA_SHARING_V1) are shared with the
-- sap_ws_202611 workshop. They are dropped only if that workshop is NOT deployed in this
-- account (its database DEMO_19865_DB is absent). Otherwise they are kept, and only the
-- change tracking this workshop switched on is switched off again.
-- Irreversible, apart from UNDROP DATABASE within the Time Travel period.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

-- 1. Listings and shares for the workshop data products (created from Lab 2 onwards): every
--    one named DP_* or WS_*, or owned by a workshop domain role (so a listing created in the
--    Snowsight form under another name is removed too).
--    Published listings are unpublished first; draft listings are dropped too, because a
--    leftover draft blocks the share from being attached to a new listing.
EXECUTE IMMEDIATE $$
DECLARE
  n_list INTEGER DEFAULT 0;
  n_share INTEGER DEFAULT 0;
BEGIN
  LET rl RESULTSET := (SHOW LISTINGS);
  LET cl CURSOR FOR rl;
  FOR r IN cl DO
    IF (STARTSWITH(r."name", 'DP_') OR STARTSWITH(r."name", 'WS_')
        OR r."owner" IN ('WS_PROCUREMENT_PROVIDER', 'WS_RISK_PROVIDER', 'WS_FINANCE_CONSUMER', 'WS_DATA_GOVERNOR')) THEN
      BEGIN
        EXECUTE IMMEDIATE 'ALTER LISTING "' || r."name" || '" UNPUBLISH';
      EXCEPTION WHEN OTHER THEN NULL;  -- drafts cannot be unpublished
      END;
      EXECUTE IMMEDIATE 'DROP LISTING IF EXISTS "' || r."name" || '"';
      n_list := n_list + 1;
    END IF;
  END FOR;
  LET rs RESULTSET := (SHOW SHARES);
  LET cs CURSOR FOR rs;
  FOR r IN cs DO
    IF (r."kind" = 'OUTBOUND' AND (STARTSWITH(r."name", 'DP_') OR STARTSWITH(r."name", 'WS_')
        OR r."owner" IN ('WS_PROCUREMENT_PROVIDER', 'WS_RISK_PROVIDER', 'WS_FINANCE_CONSUMER', 'WS_DATA_GOVERNOR'))) THEN
      EXECUTE IMMEDIATE 'DROP SHARE IF EXISTS "' || r."name" || '"';
      n_share := n_share + 1;
    END IF;
  END FOR;
  RETURN n_list || ' listing(s) and ' || n_share || ' share(s) removed';
END;
$$;

-- 2. Domain and legacy databases (dynamic tables, views, tags and bronze risk data go with them).
DROP DATABASE IF EXISTS WS_FINANCE_DB;
DROP DATABASE IF EXISTS WS_PROCUREMENT_DB;
DROP DATABASE IF EXISTS WS_RISK_DB;
DROP DATABASE IF EXISTS WS_LEGACY_BI_DB;
DROP DATABASE IF EXISTS WS_EXT_CURATED_DATA;   -- Lab 4: the mounted Marketplace dataset (only the mount; the provider's data is untouched)
DROP DATABASE IF EXISTS WS_GOVERNANCE_DB;

-- 3. SAP BDC snapshot databases: drop, or keep for sap_ws_202611.
EXECUTE IMMEDIATE $$
DECLARE
  other_ws INTEGER DEFAULT 0;
BEGIN
  LET r RESULTSET := (SHOW DATABASES LIKE 'DEMO_19865_DB');
  LET c CURSOR FOR r;
  FOR x IN c DO other_ws := other_ws + 1; END FOR;
  IF (other_ws = 0) THEN
    DROP DATABASE IF EXISTS S4_ZVENDORINFO_DP_DELTA_SHARING_V1;
    DROP DATABASE IF EXISTS S4_ZMATERIALS_DP_DELTA_SHARING_V1;
    DROP DATABASE IF EXISTS S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1;
    DROP DATABASE IF EXISTS S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1;
    RETURN 'SAP snapshot databases removed';
  ELSE
    ALTER TABLE IF EXISTS S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors"                   SET CHANGE_TRACKING = FALSE;
    ALTER TABLE IF EXISTS S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials"                   SET CHANGE_TRACKING = FALSE;
    ALTER TABLE IF EXISTS S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"   SET CHANGE_TRACKING = FALSE;
    ALTER TABLE IF EXISTS S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials" SET CHANGE_TRACKING = FALSE;
    RETURN 'SAP snapshot databases KEPT: the sap_ws_202611 workshop (DEMO_19865_DB) still uses them';
  END IF;
END;
$$;

-- 4. Warehouse and roles. Dropping a role also removes every grant it held.
DROP WAREHOUSE IF EXISTS WS_DM_WH;
DROP ROLE IF EXISTS WS_FINANCE_CONSUMER;
DROP ROLE IF EXISTS WS_PROCUREMENT_PROVIDER;
DROP ROLE IF EXISTS WS_RISK_PROVIDER;
DROP ROLE IF EXISTS WS_DATA_GOVERNOR;

-- =============================================================================
-- Setup 21 - BRONZE: load the SAP BDC snapshot (219 rows)
-- =============================================================================
-- Each table is (re)loaded only when its content differs from the original snapshot.
-- The check uses HASH_AGG, a fingerprint of every row. This keeps the step safe when
-- the sap_ws_202611 workshop already loaded the same tables, and repairs a table that
-- was changed by mistake.
-- Expected rows: vendors 50, materials 26, purchase orders 120, bill of materials 23.
-- The CSV files were copied to @WS_DM_KIT.PUBLIC.KIT_FILES/sap/ by snowsight/01_setup.sql.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE WS_DM_WH;

EXECUTE IMMEDIATE $$
DECLARE
  fp  NUMBER;
  msg VARCHAR DEFAULT '';
BEGIN
  SELECT HASH_AGG(*) INTO :fp FROM S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors";
  IF (fp IS DISTINCT FROM 8835459071979370112) THEN
    TRUNCATE TABLE S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors";
    COPY INTO S4_ZVENDORINFO_DP_DELTA_SHARING_V1."s4_zvendorinfo_dp_srv:v1"."s4custom_vendors"
      FROM @WS_DM_KIT.PUBLIC.KIT_FILES/sap/s4custom_vendors.csv
      FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' NULL_IF = ('') EMPTY_FIELD_AS_NULL = TRUE)
      ON_ERROR = ABORT_STATEMENT FORCE = TRUE;
    msg := msg || 'vendors loaded; ';
  ELSE
    msg := msg || 'vendors unchanged; ';
  END IF;

  SELECT HASH_AGG(*) INTO :fp FROM S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials";
  IF (fp IS DISTINCT FROM -4331891649563533992) THEN
    TRUNCATE TABLE S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials";
    COPY INTO S4_ZMATERIALS_DP_DELTA_SHARING_V1."s4_zmaterials_dp_srv:v1"."s4custom_materials"
      FROM @WS_DM_KIT.PUBLIC.KIT_FILES/sap/s4custom_materials.csv
      FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' NULL_IF = ('') EMPTY_FIELD_AS_NULL = TRUE)
      ON_ERROR = ABORT_STATEMENT FORCE = TRUE;
    msg := msg || 'materials loaded; ';
  ELSE
    msg := msg || 'materials unchanged; ';
  END IF;

  SELECT HASH_AGG(*) INTO :fp FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders";
  IF (fp IS DISTINCT FROM -1109194770782386673) THEN
    TRUNCATE TABLE S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders";
    COPY INTO S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"
      FROM @WS_DM_KIT.PUBLIC.KIT_FILES/sap/s4custom_purchase_orders.csv
      FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' NULL_IF = ('') EMPTY_FIELD_AS_NULL = TRUE)
      ON_ERROR = ABORT_STATEMENT FORCE = TRUE;
    msg := msg || 'purchase orders loaded; ';
  ELSE
    msg := msg || 'purchase orders unchanged; ';
  END IF;

  SELECT HASH_AGG(*) INTO :fp FROM S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials";
  IF (fp IS DISTINCT FROM -8473180998701889656) THEN
    TRUNCATE TABLE S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials";
    COPY INTO S4_ZBILLOFMATERIALS_DP_DELTA_SHARING_V1."s4_zbillofmaterials_dp_srv:v1"."s4custom_billofmaterials"
      FROM @WS_DM_KIT.PUBLIC.KIT_FILES/sap/s4custom_billofmaterials.csv
      FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' NULL_IF = ('') EMPTY_FIELD_AS_NULL = TRUE)
      ON_ERROR = ABORT_STATEMENT FORCE = TRUE;
    msg := msg || 'bill of materials loaded';
  ELSE
    msg := msg || 'bill of materials unchanged';
  END IF;

  RETURN msg;
END;
$$;

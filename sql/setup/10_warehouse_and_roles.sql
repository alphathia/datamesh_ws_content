-- =============================================================================
-- Setup 10 - Warehouse and the four domain roles
-- =============================================================================
-- A domain in a data mesh is a team that owns data end to end. In this workshop
-- each domain is simulated by one role in one account. Ownership is a privilege:
-- the role that owns a database decides what happens to it.
--
--   WS_PROCUREMENT_PROVIDER  owns DP_SUPPLIER_MASTER_V1, DP_OPEN_PURCHASE_ORDERS_V1
--   WS_RISK_PROVIDER         owns DP_SUPPLIER_RISK_V1
--   WS_FINANCE_CONSUMER      consumes the three products above, then publishes
--                            DP_FINANCIAL_EXPOSURE_V1 (built in Lab 3)
--   WS_DATA_GOVERNOR         owns the standards: tags, contract template, quality checks
--
-- All four roles are granted to SYSADMIN (so ACCOUNTADMIN can administer them)
-- and to the user who runs the setup (so you can switch to each one in the labs).
-- Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

CREATE WAREHOUSE IF NOT EXISTS WS_DM_WH
    WAREHOUSE_SIZE = XSMALL
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Data Mesh workshop (Part 1) - shared compute for setup, dynamic table refreshes and labs';

CREATE ROLE IF NOT EXISTS WS_PROCUREMENT_PROVIDER
    COMMENT = 'Procurement domain: owns supplier master and open purchase order data products';
CREATE ROLE IF NOT EXISTS WS_RISK_PROVIDER
    COMMENT = 'Supplier Risk domain: owns external risk data and the supplier risk data product';
CREATE ROLE IF NOT EXISTS WS_FINANCE_CONSUMER
    COMMENT = 'Finance domain: consumes Procurement and Risk products, publishes financial exposure';
CREATE ROLE IF NOT EXISTS WS_DATA_GOVERNOR
    COMMENT = 'Federated governance: owns tags, the data contract standard and quality checks';

GRANT ROLE WS_PROCUREMENT_PROVIDER TO ROLE SYSADMIN;
GRANT ROLE WS_RISK_PROVIDER        TO ROLE SYSADMIN;
GRANT ROLE WS_FINANCE_CONSUMER     TO ROLE SYSADMIN;
GRANT ROLE WS_DATA_GOVERNOR        TO ROLE SYSADMIN;

GRANT USAGE ON WAREHOUSE WS_DM_WH TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT USAGE ON WAREHOUSE WS_DM_WH TO ROLE WS_RISK_PROVIDER;
GRANT USAGE ON WAREHOUSE WS_DM_WH TO ROLE WS_FINANCE_CONSUMER;
GRANT USAGE ON WAREHOUSE WS_DM_WH TO ROLE WS_DATA_GOVERNOR;

-- Grant the four roles to whoever runs the setup. A scripting block is used because
-- session variables (SET + IDENTIFIER) do not work when a file runs via EXECUTE IMMEDIATE FROM.
EXECUTE IMMEDIATE $$
DECLARE
  u VARCHAR DEFAULT '"' || REPLACE(CURRENT_USER(), '"', '""') || '"';
BEGIN
  EXECUTE IMMEDIATE 'GRANT ROLE WS_PROCUREMENT_PROVIDER TO USER ' || u;
  EXECUTE IMMEDIATE 'GRANT ROLE WS_RISK_PROVIDER TO USER ' || u;
  EXECUTE IMMEDIATE 'GRANT ROLE WS_FINANCE_CONSUMER TO USER ' || u;
  EXECUTE IMMEDIATE 'GRANT ROLE WS_DATA_GOVERNOR TO USER ' || u;
  RETURN 'Four domain roles granted to ' || CURRENT_USER();
END;
$$;

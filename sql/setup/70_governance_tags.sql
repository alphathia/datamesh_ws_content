-- =============================================================================
-- Setup 70 - Federated governance: domain and owner tags
-- =============================================================================
-- A tag is a label (name = value) that can be attached to any Snowflake object and
-- is visible in Horizon Catalog. The governor defines the tags once for the whole
-- enterprise; every domain database is labelled with its domain and owning role.
-- This is the "standards central, ownership local" idea of federated governance.
--
-- The governor gets APPLY TAG on the account: it can label objects, but it cannot
-- read or change the data inside them.
-- Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
GRANT APPLY TAG ON ACCOUNT TO ROLE WS_DATA_GOVERNOR;

USE ROLE WS_DATA_GOVERNOR;
USE SCHEMA WS_GOVERNANCE_DB.STANDARDS;

CREATE TAG IF NOT EXISTS DOMAIN
    ALLOWED_VALUES 'PROCUREMENT', 'RISK', 'FINANCE', 'GOVERNANCE'
    COMMENT = 'Business domain that owns the object';
CREATE TAG IF NOT EXISTS DATA_OWNER
    COMMENT = 'Role accountable for the object and everything built from it';

ALTER DATABASE WS_PROCUREMENT_DB SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'PROCUREMENT',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_PROCUREMENT_PROVIDER';
ALTER DATABASE WS_RISK_DB SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'RISK',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_RISK_PROVIDER';
ALTER DATABASE WS_FINANCE_DB SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'FINANCE',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_FINANCE_CONSUMER';
ALTER DATABASE WS_GOVERNANCE_DB SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'GOVERNANCE',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_DATA_GOVERNOR';

USE ROLE ACCOUNTADMIN;

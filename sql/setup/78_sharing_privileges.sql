-- =============================================================================
-- Setup 78 - Sharing privileges: each domain publishes its own products
-- =============================================================================
-- In a data mesh the domain that owns a product also decides who may find it and who
-- may use it. Two account privileges let a domain role do that itself (Labs 2 and 3):
--   CREATE SHARE                  - package objects for sharing (a "share")
--   CREATE ORGANIZATION LISTING   - publish a share in the Internal Marketplace
-- The governor gets neither: governance sets standards but does not publish data.
-- Setup creates no share and no listing. Safe to run again.
-- =============================================================================
USE ROLE ACCOUNTADMIN;

GRANT CREATE SHARE ON ACCOUNT TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT CREATE SHARE ON ACCOUNT TO ROLE WS_RISK_PROVIDER;
GRANT CREATE SHARE ON ACCOUNT TO ROLE WS_FINANCE_CONSUMER;
GRANT CREATE ORGANIZATION LISTING ON ACCOUNT TO ROLE WS_PROCUREMENT_PROVIDER;
GRANT CREATE ORGANIZATION LISTING ON ACCOUNT TO ROLE WS_RISK_PROVIDER;
GRANT CREATE ORGANIZATION LISTING ON ACCOUNT TO ROLE WS_FINANCE_CONSUMER;

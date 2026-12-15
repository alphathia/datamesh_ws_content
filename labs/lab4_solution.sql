-- =============================================================================
-- LAB 4 SOLUTION - Snowflake Marketplace and Consumer Hub: use an external data product
-- =============================================================================
-- Prerequisite (in Snowsight, Lab 4 steps 1 to 3): you got the listing
-- "Snowflake Curated Data (Free)" as database WS_EXT_CURATED_DATA, with access for
-- WS_RISK_PROVIDER. Getting a listing means accepting its terms, so it is a click in
-- the interface, not part of this script.
--
-- This script is READ-ONLY. It writes nothing to the workshop databases, so the
-- 13.33% checkpoint cannot change.
--
-- HOW TO RUN: role ACCOUNTADMIN in the editor, Run All.
-- =============================================================================
USE ROLE WS_RISK_PROVIDER;
USE SECONDARY ROLES NONE;          -- act only as the Risk domain
USE WAREHOUSE WS_DM_WH;

-- A. What did we get? A read-only database delivered by the provider (nothing is copied).
SHOW DATABASES LIKE 'WS_EXT_CURATED_DATA';      -- kind = IMPORTED DATABASE

-- B. Find the indicator: the World Bank's political stability score for each country.
SELECT VARIABLE, VARIABLE_NAME
FROM WS_EXT_CURATED_DATA.PUBLIC_DATA_FREE.WORLD_BANK_ATTRIBUTES
WHERE VARIABLE_NAME ILIKE 'Political Stability%';
-- Expected: includes WDI_GOV_WGI_PV_SC | Political Stability - Governance score (0-100)

-- C. External context for Risk's own product: one row per supplier country.
--    The provider keys countries as 'country/<ISO 3-letter code>', the same code our
--    supplier data uses, so the join needs no mapping table.
WITH stability AS (
    SELECT SPLIT_PART(GEO_ID, '/', 2) AS COUNTRY_CODE,
           VALUE                      AS STABILITY_SCORE,
           DATE                       AS STABILITY_YEAR_END
    FROM WS_EXT_CURATED_DATA.PUBLIC_DATA_FREE.WORLD_BANK_TIMESERIES
    WHERE VARIABLE = 'WDI_GOV_WGI_PV_SC'
      AND GEO_ID LIKE 'country/%'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY GEO_ID ORDER BY DATE DESC) = 1   -- latest year only
)
SELECT r.COUNTRY_CODE,
       COUNT(*)                         AS SUPPLIERS,
       COUNT_IF(r.IS_HIGH_RISK)         AS HIGH_RISK_SUPPLIERS,
       ROUND(AVG(r.RISK_SCORE), 2)      AS AVG_MODEL_RISK_SCORE,
       ROUND(s.STABILITY_SCORE, 1)      AS WB_POLITICAL_STABILITY_0_100,
       s.STABILITY_YEAR_END
FROM WS_RISK_DB.GOLD.DP_SUPPLIER_RISK_V1 r
LEFT JOIN stability s ON s.COUNTRY_CODE = r.COUNTRY_CODE
GROUP BY r.COUNTRY_CODE, s.STABILITY_SCORE, s.STABILITY_YEAR_END
ORDER BY WB_POLITICAL_STABILITY_0_100;
-- Expected: 9 countries, 50 suppliers. COD has the lowest stability score and all 4 of its
-- suppliers are high risk. AUS scores high on stability, yet both its suppliers are high
-- risk: their risk is about the company, not the country. (The World Bank values change
-- once a year; the pattern is what matters.)

-- D. Only the roles you chose can use the dataset: Finance cannot.
USE ROLE WS_FINANCE_CONSUMER;
USE SECONDARY ROLES NONE;
SHOW DATABASES LIKE 'WS_EXT_CURATED_DATA';
-- Expected: no rows. Finance cannot even see that the database exists.

-- E. The checkpoint is unchanged (Finance's own product, built in Lab 3).
SELECT ROUND(100 * SUM(IFF(IS_HIGH_RISK, OPEN_ORDER_VALUE, 0)) / SUM(OPEN_ORDER_VALUE), 2) AS HIGH_RISK_SHARE_PCT
FROM WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1;
-- Expected: 13.33

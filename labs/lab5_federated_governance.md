# Lab 5: Federated Governance with Horizon Catalog

**Time:** 10 minutes. **You act as:** the governance team (`WS_DATA_GOVERNOR`, the CDO office), with one step as the Risk domain.

**By the end you can say:**
- "The governance team sets the standard and checks it automatically; domains keep ownership of their products."
- "I can trace a number in Financial Exposure back to the SAP source through lineage, and see who is using my product."
- "Access is governed and reversible: a denied query and a revoke both behave as the contract says."

> [!NOTE]
> All data is synthetic. Labs 1 to 3 must be complete.

---

## Architecture decision: how does the enterprise govern a mesh?

> **Question.** Four domains now own five products. How does the CDO office keep standards without taking ownership back?
>
> | Option | Choose it when |
> | --- | --- |
> | **Central team owns all data** | Never in a mesh: it recreates the bottleneck the mesh removes |
> | **Central standards, checked automatically; local ownership** | Always: the governance team publishes the contract template, tags, quality checks and listing standard (Labs 1 and 2) and watches metadata; each domain owns and grants its own products |
> | **No central role at all** | Never: products drift apart and nobody can answer "where does this number come from?" |
>
> **Rule of thumb:** the governance team sees **metadata** (lineage, usage, tags, quality results) across all domains, but not the **data**. Granting access is the owner's job.

## Two Snowflake terms

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Horizon Catalog** | Snowflake's built-in catalogue and governance layer: lineage, tags, quality, access history | Like the catalog in SAP Datasphere, with lineage and governance built into the platform |
| **Lineage** | The chain of objects a table is built from, recorded automatically by Snowflake | Like the where-used list and data flow in BW, but across systems and teams |

---

## Step 1: Give the governance team a metadata view (1 minute)

Role **ACCOUNTADMIN** in the editor. In a new SQL file (`lab5`), run:

```sql
USE ROLE ACCOUNTADMIN;
GRANT DATABASE ROLE SNOWFLAKE.GOVERNANCE_VIEWER TO ROLE WS_DATA_GOVERNOR;
GRANT DATABASE ROLE SNOWFLAKE.OBJECT_VIEWER     TO ROLE WS_DATA_GOVERNOR;
```

These two roles show who accessed what, the tags and the object definitions. They do not grant a single row of business data.

## Step 2: Follow the number back to SAP (3 minutes)

1. **Catalog** > search `DP_FINANCIAL_EXPOSURE_V1` in **Catalog explorer** > open it. Note the tags at the top: **DATA_OWNER** `WS_FINANCE_CONSUMER` and **DOMAIN** `FINANCE`, set in Lab 3.
2. Open the **Lineage** tab. Click the **fit** button in the toolbar. Three products feed Finance's table, each through its listing (`ORGDATACLOUD$INTERNAL$...`).
3. Hover over **DP_OPEN_PURCHASE_ORDERS_V1** and click the **<** at its left: Procurement's silver views appear.
4. Hover over **SV_PURCHASE_ORDER** and click **<** again: the SAP table `s4custom_purchase_orders` in `S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1` appears.

You followed Finance's 13.33% back across two domains and a listing to the SAP BDC data product. Nobody documented this; Snowflake recorded it.

> [!NOTE]
> The lineage graph shows only objects your role may see. That is why you look at it as ACCOUNTADMIN here. Step 3 shows what the governance team sees with its own role.

## Step 3: The governance team at work (3 minutes)

Open `labs/lab5_solution.sql`, role **ACCOUNTADMIN** in the editor, **Run All**. Step 2 of the script runs as `WS_DATA_GOVERNOR` with secondary roles off. Read the three results:

| Result | What the governance team learns |
| --- | --- |
| **2a. Who uses which product** | Every product with the roles that query it, for example `WS_FINANCE_CONSUMER` reading Procurement's products through their listings. The owner and the governance team can see adoption without asking anyone |
| **2b. Ownership tags** | Every product carries `DOMAIN` and `DATA_OWNER`. A product without them breaks the standard |
| **2c. Contracts and quality** | Every product in the contract registry, with its latest quality results. Open purchase orders shows **1 warning**: the overdue orders from Lab 1. The owner fixes it; the governance team only sees it |

> [!NOTE]
> Usage and tag history (`SNOWFLAKE.ACCOUNT_USAGE`) can lag by up to about 3 hours. If 2a or 2b is empty or incomplete, your queries from the last few hours have not arrived yet.

## Step 4: Denied, granted, revoked (3 minutes)

The same script continues (steps 3 and 4). Look at the results in order:

1. **Denied.** The governance team cannot read the data. If you run the commented query in step 3, the result is:
   ```
   Database 'WS_RISK_DB' does not exist or not authorized.
   ```
2. **Granted.** Risk grants the governance team temporary read access for an audit: `ROWS_DURING_AUDIT` = **50**.
3. **Revoked.** Risk revokes it: `GRANTS_ON_WS_RISK_DB` = **0**. The same query fails again with the same error.

Only the **owner** granted and revoked; the governance team could not do it for itself. The contract's `governance.approval` says exactly that: "WS_RISK_PROVIDER approves each access request".

---

## SAP example: governing SAP-derived products

| Situation | Decision |
| --- | --- |
| An auditor asks where Finance's exposure figure comes from | Lineage in Horizon Catalog, down to the SAP BDC data product. No spreadsheet of interfaces needed |
| An SAP field changes meaning in a new release | Lineage shows every product downstream of the SAP table; their owners are in the `DATA_OWNER` tag |
| The CDO office wants a monthly compliance report | Query the contract registry, tags and quality results with metadata-only roles, as in step 3 |
| Someone outside the domain needs the data | The owner grants and revokes, as in step 4, or publishes a listing (Lab 2). Never the governance team on the owner's behalf |

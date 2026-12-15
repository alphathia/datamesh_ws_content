# Lab 3: Internal Marketplace

**Time:** 20 minutes. **You act as:** the Finance domain (`WS_FINANCE_CONSUMER`). For one step, you act as Procurement again to approve a request.

**By the end you can say:**
- "As a consumer I look in Internal Marketplace first, judge the product by its contract, then request access from its owner."
- "Finance consumed three products and published a fourth. A consumer becomes a producer the moment its output is reused."
- "I reproduced 13.33% using only published products, with no access to Procurement's SAP tables."

> [!NOTE]
> All data is synthetic. See the disclaimer in the [README](../README.md). Lab 2 must be complete: three listings are published.

---

## Architecture decision: how do I consume a data product?

> **Question.** Finance must know how much open purchase order value sits with high-risk suppliers. Where does Finance get the data?
>
> | Option | Choose it when |
> | --- | --- |
> | **Find it in Internal Marketplace** and query it through its listing | A product already exists in your organisation. You get its contract, its owner and its quality checks with it |
> | **Request access** from the owner | The product is discoverable but not pre-approved for you. The owner decides, and the decision is recorded |
> | **Ask for a role grant** on the owner's database | Never for a published product: you would bypass the contract and the owner's approval |
> | **Copy or extract the data** into your own database | Avoid. A copy has no owner, goes stale and breaks lineage |
> | **Build your own product** on top of other products | Your result answers a new question that others will reuse. Then you become a producer and publish it |
>
> **Rule of thumb:** look in the marketplace first, judge by the contract, request access, and build on products, never on another domain's raw tables.

## Two Snowflake terms

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Internal Marketplace** | The catalog of every organisational listing your organisation has published, with search, contracts and a **Request access** button | Like the data marketplace in SAP Datasphere, restricted to your own company |
| **Listing address** | The name a consumer uses to query a listing without copying it: `"ORGDATACLOUD$INTERNAL$<listing>".<schema>.<table>` | Like calling a released API by its public name instead of reading the underlying tables |

## How to switch roles in Snowsight

Click your name at the bottom left > **Switch role**. This lab uses `WS_FINANCE_CONSUMER`, and `WS_PROCUREMENT_PROVIDER` once for the approval. Switch back to **ACCOUNTADMIN** before running any file with **Run All**.

---

## Step 1: Discover the products (3 minutes)

Session role: **WS_FINANCE_CONSUMER**.

1. **Catalog** > **Internal Marketplace**. You see the three products published in Lab 2.
2. Open **Open purchase orders (Procurement)**. Read it as a consumer:
   - **Overview**: business purpose, owner, grain, freshness, business terms and quality checks. This is the contract from Lab 1, not text someone retyped.
   - **Data dictionary**: every column with its description.
   - **Quick start examples**: a query you can copy.
   - On the right: support contact, request approver, documentation link (the full contract in the repository).
3. Note the button: **Request access**. Finance can find this product, but not use it yet.
4. Go back and open **Supplier master** and **Supplier risk**. Instead of **Request access** they show **Query in Workspaces** and a **Ready to Query** panel: Finance is pre-approved.

## Step 2: Try before you are approved (2 minutes)

In a new SQL file (`lab3`), run:

```sql
USE ROLE WS_FINANCE_CONSUMER;
USE SECONDARY ROLES NONE;   -- act only as Finance (see Lab 0)
USE WAREHOUSE WS_DM_WH;

SELECT COUNT(*) FROM "ORGDATACLOUD$INTERNAL$DP_SUPPLIER_RISK_V1".GOLD.DP_SUPPLIER_RISK_V1;               -- 50
SELECT COUNT(*) FROM "ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1".GOLD.DP_OPEN_PURCHASE_ORDERS_V1; -- error
```

**Expected:** the first query returns **50**. The second fails with:

```
Listing ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1 does not exist or not authorized.
```

Discovery is not access.

> [!TIP]
> Why `USE SECONDARY ROLES NONE`? Snowsight normally lets you use all your roles at once. If you still have ACCOUNTADMIN, the second query would succeed and hide the real Finance boundary.

## Step 3: Request access, and approve it as the owner (4 minutes)

**As Finance** (session role `WS_FINANCE_CONSUMER`):

1. **Catalog** > **Internal Marketplace** > **Open purchase orders (Procurement)** > **Request access**.
2. The **Request access** dialog shows *as `WS_FINANCE_CONSUMER`*: the role that will get access (it defaults to your session role). Under **Reason for access** write, for example, *"Finance needs open purchase order value per supplier to measure exposure to high-risk suppliers."* Click **Submit request**.
3. You see **Request sent**. Click **Done**. The button now reads **Request pending**.

**As Procurement** (switch the session role to `WS_PROCUREMENT_PROVIDER`):

4. **Data sharing** > **Internal sharing** > **Requests** tab > **Needs review**. One request: *Open purchase orders*, requested for `WS_FINANCE_CONSUMER`, status **Pending**.
5. Click the request. The **Access Request** dialog shows who asked, the **Requested role** `WS_FINANCE_CONSUMER` and the reason. Click **Grant access**. The message *Access granted. Request marked as resolved* appears and *Needs review* shows **No pending requests**.

**As Finance again** (switch back to `WS_FINANCE_CONSUMER`): rerun the second query from Step 2. **Expected:** **35**.

The owner approved a role, not a person, and Snowflake recorded who asked, why, and who approved. Nobody gave Finance access to `WS_PROCUREMENT_DB`: that database is still closed to Finance.

## Step 4: Build Finance's product and check the number (6 minutes)

Switch the session role back to **ACCOUNTADMIN**, open `labs/lab3_solution.sql` and read sections **A** to **C** before you run anything:

- **A** reads the three products only through their listing addresses.
- **B** creates `WS_FINANCE_DB.GOLD.DP_FINANCIAL_EXPOSURE_V1`, a dynamic table that joins them. Each input is wrapped in `DYNAMIC_TABLE_REFRESH_BOUNDARY(...)`: *"this is another team's product; refresh on your own schedule and do not try to refresh theirs."* Snowflake requires it when a dynamic table reads a shared dynamic table.
- **C** is the checkpoint query.

**Run All.** Section C returns:

| HIGH_RISK_SHARE_PCT | HIGH_RISK_OPEN_VALUE | TOTAL_OPEN_VALUE | HIGH_RISK_SUPPLIERS |
| --- | --- | --- | --- |
| **13.33** | 4939484.84 | 37057350.34 | 4 |

You reproduced the number with no access to Procurement's or Risk's databases, and none to the SAP tables.

## Step 5: A consumer becomes a producer (3 minutes)

The same run continued with sections **D** and **E**. Scroll through the results:

- **D** makes it a data product, exactly as in Lab 1: register the contract `contracts/dp_financial_exposure_v1.yaml`, comments, ownership tags, steward contact and two blocking quality checks. `CHECK_PRODUCT` returns **10 rows, all PASS**.
- **E** publishes it with governance's listing standard.

**Expected last result:** `DP_FINANCIAL_EXPOSURE_V1 | PUBLISHED | ORGDATACLOUD$INTERNAL$DP_FINANCIAL_EXPOSURE_V1`.

**In the interface:** **Catalog** > **Internal Marketplace** now shows four products. "Financial exposure to supplier risk (Finance)" is discoverable by everyone and pre-approved for `WS_DATA_GOVERNOR`, the CDO office, which can query it without asking.

## Step 6: Look at the chain (2 minutes)

| Product | Owner | Built from |
| --- | --- | --- |
| Supplier master | Procurement | SAP vendor master (bronze) |
| Open purchase orders | Procurement | SAP purchase orders (bronze) |
| Supplier risk | Risk | SAP vendor master plus external risk data |
| **Financial exposure** | **Finance** | **The three products above, through their listings** |

Finance owns its product, its contract and its quality checks. If Procurement changes the definition of "open", Finance learns it from a new contract version, not from a broken report.

---

## Why "listing address" and not "Get"?

In a real organisation, Finance runs its own Snowflake account. There, **Get** mounts the listing as a read-only database (for example `FINANCE_OPEN_ORDERS`), and Finance queries that name. In this workshop all four domains live in **one** account, and Snowflake does not let an account mount its own listing. The listing address gives the same governed, copy-free access without mounting. The instructor shows the mounted version on a slide.

## SAP example: building on SAP-derived products

| Situation | Decision |
| --- | --- |
| Finance needs SAP purchase orders | Do not ask for access to the SAP BDC data product or the SAP tables. Use Procurement's published product, which carries the business definition of "open" |
| Finance needs a field the product does not have (for example payment terms) | Request it from the owner: a new contract version. Do not go around the owner to the SAP tables |
| Finance's result is useful to others (Treasury, Audit) | Publish it, as you did here. It is now a consumer-aligned product: SAP supplies the system of record, Snowflake the system of context |
| Your legacy BI report shows 12.98%, not 13.33% | The legacy view counts **all** orders, the product counts **open** orders. Which is right is a semantic question, and the subject of Part 2 |

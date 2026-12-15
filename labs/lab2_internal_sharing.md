# Lab 2: Internal Sharing

**Time:** 20 minutes. **You act as:** the Procurement domain (`WS_PROCUREMENT_PROVIDER`), then the Risk domain (`WS_RISK_PROVIDER`).

**By the end you can say:**
- "Inside one account a role grant is enough for a known consumer; I publish an organisational listing when consumers must be able to find the product themselves."
- "Serving a product means share plus listing. Discovery and access are two separate settings, and the domain owner controls both."

> [!NOTE]
> All data is synthetic. See the disclaimer in the [README](../README.md). Lab 1 must be complete: the three products have registered contracts.

---

## Architecture decision: how do I serve a data product?

> **Question.** Procurement's open purchase orders are now a data product. How should Finance, and teams we do not know about yet, get to it?
>
> | Option | Choose it when |
> | --- | --- |
> | **Role grant** (`GRANT SELECT ... TO ROLE`) | One known consumer team in the same account, and nobody else needs to find the product |
> | **Organisational listing** in Internal Marketplace | Consumers in your organisation should be able to **find** the product themselves, read its contract, and **request** access from the owner |
> | **Private listing** to another organisation | A partner outside your organisation needs governed access (shown in the External Sharing demo) |
> | **Public listing** on Snowflake Marketplace | Anyone may find and get the product (rare for SAP-derived data) |
>
> **Rule of thumb:** a known consumer next door gets a grant; an organisation that should discover products gets a listing. A listing separates two decisions: **who can discover** the product and **who can access** it.

## Two Snowflake terms

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Share** | A named package of objects (here one gold dynamic table) that other teams can query without a copy being made | Like exposing a released CDS view instead of copying its data |
| **Organisational listing** | A share published in **Internal Marketplace** with a title, description, contacts and two rules: who can discover it and who can access it | Like a Datasphere data product in the data marketplace of your own company |

The governance team publishes a **listing standard**: the procedure `LISTING_MANIFEST` turns a registered contract into the listing text, so nobody retypes it.

## How to switch roles in Snowsight

Listings are owned by the role that creates them. Before Step 2, switch the **session role**: click your name at the bottom left > **Switch role** > `WS_PROCUREMENT_PROVIDER`. Switch back to **ACCOUNTADMIN** before running any file with **Run All**.

---

## Step 1: Look at the listing text governance generates (2 minutes)

In a new SQL file (`lab2`), run:

```sql
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;
USE WAREHOUSE WS_DM_WH;
CALL WS_GOVERNANCE_DB.STANDARDS.LISTING_MANIFEST('DP_OPEN_PURCHASE_ORDERS_V1', ARRAY_CONSTRUCT(), TRUE);
```

The result is a **listing manifest**: the listing definition in YAML. Every line comes from the contract: the business purpose, owner, grain, freshness, business terms, quality checks, an example query and a link to the full contract. Note two settings at the end: `discovery` (everyone can find it) and `request_approval_type: REQUEST_AND_APPROVE_IN_SNOWFLAKE` (access only on request). There is no `access` section: nobody is pre-approved.

Copy the first paragraph of the description (the business purpose); you need it in Step 2.

## Step 2: Publish open purchase orders in the Snowsight form (8 minutes)

Session role: **WS_PROCUREMENT_PROVIDER** (see above).

1. **Data sharing** > **Internal sharing** > **Create listing**.
2. **Select data for listing** > **Select** > `WS_PROCUREMENT_DB` > `GOLD` > **Dynamic Tables** > tick `DP_OPEN_PURCHASE_ORDERS_V1` > **Done**.
   > [!WARNING]
   > The picker also lists the SAP databases (`S4_Z*_DP_DELTA_SHARING_V1`) and your `SILVER` schema, because Procurement can read them. **Never select them.** Only gold is shared; bronze is SAP's data product and silver is private.
3. **Share identifier**: replace the generated name with `DP_OPEN_PURCHASE_ORDERS_V1_SHARE`. Click **Create Listing**.
4. In **Edit listing title**:
   - **Listing title**: `Open purchase orders (Procurement)`
   - **Uniform Listing Locator**: click the pencil and set it to `DP_OPEN_PURCHASE_ORDERS_V1`. This is the product's address, `ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1`, which Finance uses in Lab 3. It can only be changed before publishing.
   - **Save**.
5. **Description**: paste the business purpose from Step 1. **Save**.
6. **Details** > **Add Support Contact** > **Use custom email or URL** > `procurement-data@example.com` > **Save**.
7. **Access control**:
   - **Grant access** > *Who can access this data product?*: leave **No accounts or roles are pre-approved**.
   - **Allow discovery** > *Who else can discover the listing and request access?*: **Selected accounts and roles**, then under **Accounts** select your own account (it shows *All roles*).
   - **Set up request approval flow** > **Manage requests in Snowflake** > approver email `procurement-data@example.com` > **Done**.
   - **Save**.
8. Check the **Publishing guide** on the right: every step is ticked. Click **Publish**, then **Done**.

You just made two separate decisions: **everyone in your account can find** the product, **nobody can use it** until Procurement approves a request.

## Step 3: Complete the listing from the contract (2 minutes)

The form holds only what you typed. Let governance's standard fill in the rest of the contract: full description, documentation link, example query and data dictionary.

Switch the session role back to **ACCOUNTADMIN**, open `sql/listings/dp_open_purchase_orders_v1.sql` and **Run All**.

**Expected last result:** `DP_OPEN_PURCHASE_ORDERS_V1 | PUBLISHED | ORGDATACLOUD$INTERNAL$DP_OPEN_PURCHASE_ORDERS_V1`. The script found your listing and updated it rather than creating a second one.

## Step 4: Risk publishes by SQL (3 minutes)

Not every listing needs the form. The Risk team publishes theirs as code. Open `sql/listings/dp_supplier_risk_v1.sql` and read its three steps:

1. `CREATE SHARE` and `GRANT SELECT ON DYNAMIC TABLE ... TO SHARE`: package only the gold table.
2. `CALL ... LISTING_MANIFEST('DP_SUPPLIER_RISK_V1', ARRAY_CONSTRUCT('WS_FINANCE_CONSUMER'), FALSE)`: the listing text, with **Finance pre-approved**: no request needed.
3. `CREATE ORGANIZATION LISTING ... PUBLISH = TRUE`.

Role **ACCOUNTADMIN** in the editor, **Run All**. Expected last result: `DP_SUPPLIER_RISK_V1 | PUBLISHED | ...`.

## Step 5: Publish the supplier master and check (3 minutes)

Open `labs/lab2_solution.sql`, role **ACCOUNTADMIN**, **Run All**. It publishes `DP_SUPPLIER_MASTER_V1` (Finance pre-approved) and re-applies the other two safely.

**Expected last result:**

| LISTING | TITLE | STATE | OWNER_ROLE |
| --- | --- | --- | --- |
| DP_OPEN_PURCHASE_ORDERS_V1 | Open purchase orders (Procurement) | PUBLISHED | WS_PROCUREMENT_PROVIDER |
| DP_SUPPLIER_MASTER_V1 | Supplier master (Procurement) | PUBLISHED | WS_PROCUREMENT_PROVIDER |
| DP_SUPPLIER_RISK_V1 | Supplier risk (Supply Chain Risk) | PUBLISHED | WS_RISK_PROVIDER |

Each listing is owned by its domain, not by an administrator.

**In the interface:** **Catalog** > **Internal Marketplace** shows the three products. "Open purchase orders" carries the badge **By request**.

## Step 6: Discovery is not access (2 minutes)

| Product | Who can discover it | Who can access it without asking |
| --- | --- | --- |
| Open purchase orders | Everyone | Nobody: access only after the owner approves a request |
| Supplier master | Everyone | `WS_FINANCE_CONSUMER` |
| Supplier risk | Everyone | `WS_FINANCE_CONSUMER` |

Discovery tells the organisation the product exists and what its contract promises. Access is the owner's decision, product by product. In Lab 3 you switch sides and become Finance.

---

## SAP example: where does an SAP-derived product belong?

| Situation | Decision |
| --- | --- |
| The SAP BDC data product itself (bronze) | Do not list it again. SAP BDC Connect already shares it into Snowflake; consumers who need the raw SAP object use it directly, under SAP's governance |
| A Snowflake product derived from SAP data, used by one team next door | A role grant is enough |
| A Snowflake product derived from SAP data that the organisation should find and request | An organisational listing, like the open purchase orders |
| Any SAP-derived product leaving the organisation | First check the SAP agreement and BDC Connect usage rights (recorded in the contract's `governance.usage_rights`) |

**Why the SAP databases appear in the picker:** Procurement can read the SAP bronze tables, so the form offers them. Being able to read data does not mean you may republish it. The rule "only gold is shared" is enforced by the owner's judgement and by the review in Lab 5, not by the form.

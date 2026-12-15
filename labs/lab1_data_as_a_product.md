# Lab 1: Data as a Product

**Time:** 25 minutes. **You act as:** the Procurement domain, role `WS_PROCUREMENT_PROVIDER`.

**By the end you can say:**
- "I create a data product when a dataset has a named owner, a consumer outside my domain, and a reuse case. Otherwise it stays a gold table."
- "A data product on Snowflake is data plus a contract: owner, grain, keys, measures, freshness and quality, recorded in Horizon Catalog."
- "Quality is a commitment the owner makes and measures with data metric functions, not something central IT checks afterwards."
- "An SAP BDC data product already answers some of the eight questions; my contract only adds what the Snowflake-side product changes."

> [!NOTE]
> All data is synthetic. See the disclaimer in the [README](../README.md).

---

## Architecture decision: when do I create a data product?

> **Question.** The Procurement team has a gold table of open purchase orders. Finance wants to use it. Should Procurement turn it into a data product?
>
> | Option | Choose it when |
> | --- | --- |
> | **Keep it a gold table** inside the domain | Only your own team uses it, or it is still changing every week |
> | **Give one team a one-off copy or extract** | A single, short-lived request with no expectation of reuse. Beware: copies outlive their purpose and nobody owns them |
> | **Use an existing product** instead of building one | Someone already publishes it, for example an SAP BDC data product for the raw SAP object |
> | **Make it a data product** | All three are true: a **named owner** will stand behind it, there is a **consumer outside your domain**, and the data will be **reused** |
>
> **Rule of thumb:** named owner + outside consumer + reuse = data product. Anything less stays a gold table.

For the open purchase orders all three are true: Procurement owns them, Finance needs them, and Supply Chain will reuse them. So, a data product.

## How to run the SQL in this lab

In your Git workspace **datamesh_ws**, click **+ Add new** > **SQL File** and name it `lab1`. Copy each SQL block into it, place the cursor in the block and click **Run** (Ctrl + Enter; Mac: Cmd + Enter). Start every session with:

```sql
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;   -- act only as Procurement (see Lab 0, stop 5)
USE WAREHOUSE WS_DM_WH;
```

---

## Step 1: Read the contract (5 minutes)

A **data contract** is the promise the owner makes to every consumer. Open `contracts/dp_open_purchase_orders_v1.yaml` in your workspace. Its sections answer the eight questions every product owner must answer:

| # | Question | Section in the contract | The answer for open purchase orders |
| --- | --- | --- | --- |
| 1 | What business problem does it address? | `business_purpose` | What the company is still committed to buy, and from whom |
| 2 | Who is accountable for it? | `ownership` | `WS_PROCUREMENT_PROVIDER`; Head of Procurement Operations |
| 3 | What do its terms and measures mean? | `semantics` | "Open" means SAP status OPEN; `OPEN_ORDER_VALUE` = quantity x price |
| 4 | What does each record represent? | `granularity` | One row per open purchase order; key `PO_ID` |
| 5 | How does the owner validate it? | `quality` | Four checks, run whenever the data changes |
| 6 | How frequently is it updated? | `freshness` | Within one day of the SAP source |
| 7 | Who can discover and access it? | `governance` | Everyone can find it; access on approval by Procurement |
| 8 | How can another team use it? | `consumption` | Columns, an example query, a support contact |

Look at `semantics.note`: the contract says plainly that it counts **open** orders only. Keep that in mind; it matters at the end of the workshop. Part 2 of the workshop turns this plain-text semantics section into a machine-readable semantic model.

## Step 2: Register the contract with governance (2 minutes)

The governance team publishes one standard (`contracts/TEMPLATE.yaml`) and a procedure that checks every contract against it. Registering puts your contract in the enterprise **contract registry**.

```sql
CALL WS_GOVERNANCE_DB.STANDARDS.REGISTER_CONTRACT('contracts/dp_open_purchase_orders_v1.yaml');
```

**Expected:** 11 rows, all **PASS**; the last row reads `Registered | DP_OPEN_PURCHASE_ORDERS_V1 1.0.0 stored in ...`. A missing field would show **FAIL** with the reason, and nothing would be stored.

```sql
SELECT PRODUCT_NAME, PRODUCT_VERSION, STATUS, DOMAIN, OWNER_ROLE, GRAIN, TARGET_LAG
FROM WS_GOVERNANCE_DB.STANDARDS.DATA_CONTRACTS;
```

Governance owns the registry; you, the domain, own the content. That is federated governance.

## Step 3: Describe the product (3 minutes)

The business purpose becomes the table **comment**, and every column gets its description from the contract. Horizon Catalog shows both to anyone who finds the product.

```sql
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 SET COMMENT =
  'Open purchase order commitments from SAP S/4HANA, one row per open order, so that Finance and Supply Chain can measure what the company is still committed to buy and from whom.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.PO_ID                IS 'SAP purchase order number. Primary key.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.VENDOR_ID            IS 'SAP vendor number of the supplier. Joins to DP_SUPPLIER_MASTER_V1 and DP_SUPPLIER_RISK_V1.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.MATERIAL_ID          IS 'SAP material number ordered.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.MATERIAL_DESCRIPTION IS 'Material description from the SAP material master.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.ORDER_QUANTITY       IS 'Ordered quantity, in the material''s unit of measure.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.UNIT_PRICE           IS 'Net price per unit of measure.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.OPEN_ORDER_VALUE     IS 'Value still committed on the order, ORDER_QUANTITY x UNIT_PRICE.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.ORDER_DATE           IS 'Date the purchase order was created.';
COMMENT ON COLUMN WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1.DELIVERY_DATE        IS 'Delivery date agreed with the supplier.';
```

## Step 4: Label it with owner and steward (2 minutes)

**Tags** record the domain and the owning role on the product itself. A **contact** tells consumers whom to ask; Horizon Catalog shows it next to the product.

```sql
ALTER TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 SET TAG
    WS_GOVERNANCE_DB.STANDARDS.DOMAIN = 'PROCUREMENT',
    WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER = 'WS_PROCUREMENT_PROVIDER';
ALTER TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 SET CONTACT
    STEWARD = WS_GOVERNANCE_DB.STANDARDS.PROCUREMENT_DATA_TEAM;
```

(`ALTER TABLE` is used on purpose: tags and contacts are set with `ALTER TABLE` even on a dynamic table.)

## Step 5: Measure it with quality checks (4 minutes)

A **data metric function** (DMF) measures one aspect of quality, for example how many values in a column are empty. An **expectation** is the rule the result must meet, for example `VALUE = 0`. Snowflake runs the checks itself; `TRIGGER_ON_CHANGES` means "whenever the data changes".

Three checks are Snowflake system functions. The fourth, `PAST_DUE_COUNT`, is the governance team's own standard: it counts dates before the business key date, so on open orders it counts **deliveries that are overdue**.

```sql
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1 SET DATA_METRIC_SCHEDULE = 'TRIGGER_ON_CHANGES';
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.NULL_COUNT ON (PO_ID) EXPECTATION PO_ID_NOT_NULL (VALUE = 0);
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.DUPLICATE_COUNT ON (PO_ID) EXPECTATION PO_ID_UNIQUE (VALUE = 0);
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1
    ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.NULL_COUNT ON (VENDOR_ID) EXPECTATION VENDOR_ID_NOT_NULL (VALUE = 0);
ALTER DYNAMIC TABLE WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1
    ADD DATA METRIC FUNCTION WS_GOVERNANCE_DB.STANDARDS.PAST_DUE_COUNT ON (DELIVERY_DATE) EXPECTATION NO_OVERDUE_OPEN_ORDERS (VALUE = 0);
```

## Step 6: See the results, including a failure (4 minutes)

Scheduled checks write their results a few minutes after the data changes. To see them now, evaluate the expectations on demand:

```sql
SELECT METRIC_NAME, EXPECTATION_NAME, EXPECTATION_EXPRESSION, VALUE, EXPECTATION_VIOLATED
FROM TABLE(SYSTEM$EVALUATE_DATA_QUALITY_EXPECTATIONS(
    REF_ENTITY_NAME => 'WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1'));
```

**Expected:** 4 rows. Three have `EXPECTATION_VIOLATED = FALSE`. One fails:

| EXPECTATION_NAME | VALUE | EXPECTATION_VIOLATED |
| --- | --- | --- |
| NO_OVERDUE_OPEN_ORDERS | **35** | **TRUE** |

**All 35 open orders are past their delivery date.** The contract marks this check as `severity: warning`: the data is still usable, but the owner must act. Discuss with your neighbour:
- Is an open order that is two years overdue still a real commitment, or an order nobody closed in SAP?
- If those orders should have been closed, what happens to the exposure number Finance is about to calculate?
- Whose job is it to fix this: Finance, central IT, or Procurement?

The answer to the last question is the point of this lab: **the owner measures and owns quality**. A consumer sees the result; only the owner can fix the cause, here by cleaning up open orders in SAP.

**In the interface:** **Catalog** > **Explorer** > `WS_PROCUREMENT_DB` > `GOLD` > `DP_OPEN_PURCHASE_ORDERS_V1`. The table page now shows the description, column comments, tags and contact, and its **Data Quality** tab lists the checks; scheduled results appear there after the data next changes.

## Step 7: Check the product against its contract (2 minutes)

Governance provides one more tool: a check that compares the live product with its registered contract.

```sql
CALL WS_GOVERNANCE_DB.STANDARDS.CHECK_PRODUCT('DP_OPEN_PURCHASE_ORDERS_V1');
```

**Expected:** 12 rows: 11 **PASS** and 1 **WARN** (`Check NO_OVERDUE_OPEN_ORDERS (warning)`, `VALUE = 35`). C1 to C8 confirm the contract is registered, the description, columns, tags, freshness and schedule match it; Q1 to Q4 are the quality checks. If a row says FAIL, its EXPECTED and ACTUAL columns show what to correct.

This is what makes the gold table a **data product**: data plus a contract that is registered, visible and measured.

## Step 8: Complete the other two products (1 minute)

Labs 2 and 3 need all three products. Open `labs/lab1_solution.sql`, role **ACCOUNTADMIN**, **Run All**. It repeats your steps (safely) and applies the finished contracts to `DP_SUPPLIER_MASTER_V1` and `DP_SUPPLIER_RISK_V1`.

**Expected last result:**

| PRODUCT | OWNER_ROLE | CONTRACT_CHECKS |
| --- | --- | --- |
| DP_OPEN_PURCHASE_ORDERS_V1 | WS_PROCUREMENT_PROVIDER | checks PASS 11, WARN 1, FAIL 0 |
| DP_SUPPLIER_MASTER_V1 | WS_PROCUREMENT_PROVIDER | checks PASS 11, WARN 0, FAIL 0 |
| DP_SUPPLIER_RISK_V1 | WS_RISK_PROVIDER | checks PASS 11, WARN 0, FAIL 0 |

---

## SAP example: what does SAP BDC already answer?

The bronze table `S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1` is itself an SAP BDC data product. SAP publishes it with its own description and metadata, so some of the eight questions are already answered at the source. Your contract only adds what the Snowflake-side product changes.

| # | Question | Already answered by the SAP BDC data product | Added by DP_OPEN_PURCHASE_ORDERS_V1 |
| --- | --- | --- | --- |
| 1 | Business purpose | Purchase order data of the SAP system | Open commitments, for Finance and Supply Chain |
| 2 | Ownership | SAP application owner | The Procurement domain on Snowflake |
| 3 | Semantics | SAP field meanings, such as order status | "Open" = status OPEN; `OPEN_ORDER_VALUE` |
| 4 | Granularity | Purchase order | Open purchase orders only, with material description |
| 5 | Quality | Validated by the SAP application | Checks on the product, including overdue orders |
| 6 | Freshness | Set by SAP BDC | Within one day of the source |
| 7 | Governance | Shared into Snowflake by BDC Connect | Who in the enterprise may find and use the result |
| 8 | Consumption | Catalog-linked database | Listing in Internal Marketplace (Lab 2) |

**Decision applied to SAP:** don't rebuild what SAP BDC already publishes; consume it as bronze. Create a Snowflake data product only when you add something a consumer outside your domain will reuse, here "open orders only, with value". If you only need the raw SAP object, use the SAP BDC data product directly.

**Before publishing SAP-derived data**, check the customer's SAP agreement and the BDC Connect usage rights. The contract records this in `governance.usage_rights`.

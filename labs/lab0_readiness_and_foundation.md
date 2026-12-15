# Lab 0: Readiness check and tour of the domain foundation

**Time:** 25 minutes. You run the checks; the instructor narrates the tour and you follow along in your own account.

**Architecture question:** how do domains, ownership and medallion layers map onto Snowflake databases, schemas and roles?

**By the end you can say:**
- "My environment is ready, and I know which objects the setup built for me and why."
- "A domain on Snowflake is a database or schema plus an owning role; ownership is a privilege, not an org chart."
- "Bronze is the SAP BDC data product used in place, silver is private to the domain, and only gold is a candidate for sharing."
- "A gold dynamic table is not yet a data product. Something is still missing."

> [!NOTE]
> All data is synthetic. See the disclaimer in the [README](../README.md).

## How to run the SQL in this lab

In your Git workspace **datamesh_ws**, click **+ Add new** > **SQL File** and name it `lab0`. Copy each SQL block from this guide into it, place the cursor in the block and click **Run** (or **Ctrl + Enter**; Mac: **Cmd + Enter**) to run only that block. Start with the role **ACCOUNTADMIN**.

---

## Part A: Am I ready? (5 minutes)

1. Open `sql/validation/readiness_check.sql`, role **ACCOUNTADMIN**, **Run All**.
2. Confirm row **R00 OVERALL = READY**. If not, R00's FIX column names the root-cause row: follow that row's FIX column and tell the instructor.
3. Read three rows closely:

| Row | What it says | Why it matters |
| --- | --- | --- |
| **R12** | 13.33% of open purchase order value (4,939,484.84 of 37,057,350.34) sits with 4 suppliers rated HIGH or CRITICAL | The answer Finance needs. The check computed it with administrator rights. In Lab 3, Finance must reproduce it **without** access to Procurement's SAP data |
| **R16 to R18** | `WS_FINANCE_CONSUMER` is DENIED on bronze, silver and even gold | Today Finance has no path to the data at all |
| **R19** | `WS_RISK_PROVIDER` is DENIED on Procurement's silver | Domains keep their internals private from each other too |

**Why the check uses `USE SECONDARY ROLES NONE`.** Snowsight normally activates *all* the roles you hold at once: the role you picked is the *primary* role, and the others are *secondary* roles. Because you also hold `ACCOUNTADMIN`, a test as `WS_FINANCE_CONSUMER` would quietly borrow the administrator's privileges and see everything. Switching secondary roles off makes the test see exactly what a Finance user would see. You will try both in Part B, stop 5.

---

## Part B: Tour of the foundation (15 minutes)

### Stop 1: A domain is a database plus an owning role

```sql
USE ROLE ACCOUNTADMIN;
SHOW DATABASES LIKE 'WS%';
```

Look at the **owner** column. Each domain database belongs to its domain role:

| Database | Owner | Domain |
| --- | --- | --- |
| `WS_PROCUREMENT_DB` | `WS_PROCUREMENT_PROVIDER` | Procurement |
| `WS_RISK_DB` | `WS_RISK_PROVIDER` | Supplier Risk |
| `WS_FINANCE_DB` | `WS_FINANCE_CONSUMER` | Finance (empty until Lab 3) |
| `WS_GOVERNANCE_DB` | `WS_DATA_GOVERNOR` | Governance standards |
| `WS_LEGACY_BI_DB` | `ACCOUNTADMIN` | The old central BI layer |
| `WS_DM_KIT` | `ACCOUNTADMIN` | Workshop plumbing (Git connection), not part of the mesh |

The owner of a database decides what is created in it and who may read it. **Ownership is a privilege held by a role, not a line in an org chart.** SAP comparison: like a Datasphere space whose members and sharing are controlled by the space, not by a central BW team.

The governance team labelled every domain database with a **tag**, a name = value label that Horizon Catalog shows next to the object:

```sql
SELECT SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DOMAIN',     'WS_PROCUREMENT_DB', 'DATABASE') AS DOMAIN,
       SYSTEM$GET_TAG('WS_GOVERNANCE_DB.STANDARDS.DATA_OWNER', 'WS_PROCUREMENT_DB', 'DATABASE') AS DATA_OWNER;
```

Expected: `PROCUREMENT` and `WS_PROCUREMENT_PROVIDER`.

### Stop 2: Bronze is the SAP BDC data product, used in place

```sql
USE WAREHOUSE WS_DM_WH;
SELECT * FROM S4_ZPURCHASEORDERS_DP_DELTA_SHARING_V1."s4_zpurchaseorders_dp_srv:v1"."s4custom_purchase_orders"
LIMIT 10;
```

- The database, schema and table names are exactly those of the SAP BDC data product. The schema and table names are lowercase and contain `:`, so they must be written in double quotes.
- In a real landscape this database is **catalog-linked**: SAP BDC shares it into Snowflake through BDC Connect, and nothing is copied. Here it is a synthetic snapshot with the same names.
- **Bronze rule:** read-only, used in place, never copied. Procurement may read it; Finance may not.

SAP comparison: the SAP BDC data product is the source-aligned product of the system of record, comparable to a released CDS view with a stable interface.

### Stop 3: Silver is private to the domain

```sql
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;
SELECT PO_ID, VENDOR_ID, ORDER_QUANTITY, UNIT_PRICE, ORDER_VALUE, PO_STATUS, IS_OPEN
FROM WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER
LIMIT 10;
```

Compare with Stop 2. Silver is where the domain applies **its own rules**: readable column names, fixed-precision numbers, a computed `ORDER_VALUE`, and the business rule "an order is open when its status is OPEN" (`IS_OPEN`). These views are never shared: if Procurement changes them tomorrow, no other team breaks.

SAP comparison: a BW propagation layer, or a set of CDS views that one team keeps for itself.

### Stop 4: Gold is a dynamic table

```sql
SHOW DYNAMIC TABLES IN SCHEMA WS_PROCUREMENT_DB.GOLD;
```

A **dynamic table** stores the result of a query and keeps it up to date by itself, never older than its **target lag** (here `1 day`, to keep trial credit use low). Look at the columns `target_lag`, `refresh_mode` (INCREMENTAL: only changes are processed) and `scheduling_state` (ACTIVE).

Now look at it in the interface: **Catalog** > **Explorer** > `WS_PROCUREMENT_DB` > `GOLD` > `DP_OPEN_PURCHASE_ORDERS_V1`.
- **Graph** tab: the chain from the SAP bronze table through the silver views to this table.
- **Refresh history** tab: when it was last refreshed and how long that took.

Why gold is a dynamic table and not a view: a dynamic table holds its own results, so it can be shared with another team without exposing the silver views and bronze tables underneath it.

### Stop 5: The access boundary, and the secondary-roles trap

Try to read Procurement's gold as Finance, first with secondary roles **on**:

```sql
USE ROLE WS_FINANCE_CONSUMER;
USE SECONDARY ROLES ALL;
SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1;
```

It returns **35**. Finance has no grant on this table; the query only works because your other roles, including `ACCOUNTADMIN` and the table's owner `WS_PROCUREMENT_PROVIDER`, are active in the background as secondary roles. Now switch secondary roles **off**:

```sql
USE SECONDARY ROLES NONE;
SELECT COUNT(*) FROM WS_PROCUREMENT_DB.GOLD.DP_OPEN_PURCHASE_ORDERS_V1;
```

Expected error:

```
SQL compilation error:
Database 'WS_PROCUREMENT_DB' does not exist or not authorized. Your primary role
WS_FINANCE_CONSUMER must have USAGE or any other privilege granted on DATABASE WS_PROCUREMENT_DB.
```

That is the real Finance view, and the error is the result we want: the access boundary works. Read the message closely:
- "does not exist **or** not authorized": Snowflake does not return the data, and does not say which of the two applies.
- "Your **primary role** ... must have USAGE": only the primary role counts now. To get in, Finance needs a privilege on Procurement's database, which it will receive the governed way, through a listing, in Lab 3.

**Every access test in this workshop starts with `USE SECONDARY ROLES NONE`.**

Return to normal:

```sql
USE ROLE ACCOUNTADMIN;
USE SECONDARY ROLES ALL;
```

### Stop 6: The legacy report

```sql
SELECT * FROM WS_LEGACY_BI_DB.REPORTING.VW_SUPPLIER_RISK LIMIT 10;
```

Before the mesh, a central BI team built this report directly on the SAP tables and the raw risk data of another team. It works, but no domain owns it, and nobody has promised what it means or how fresh it is. Keep it in mind: it comes back at the end of the workshop.

---

## Part C: Is a gold table a data product yet? (5 minutes)

Take `DP_OPEN_PURCHASE_ORDERS_V1` and tick what it already has.

| A data product needs | Does the gold table have it? |
| --- | --- |
| A named, accountable owner | ✅ `WS_PROCUREMENT_PROVIDER` owns it |
| Fresh, reliable data | ✅ Refreshed automatically, within a target lag |
| A description of its grain, keys, measures and meaning that a consumer can rely on | ❌ Only a one-line comment |
| Quality checks the owner commits to and measures | ❌ None |
| A way for other teams to find it | ❌ Nobody outside Procurement can see it exists |
| A governed way for other teams to get access | ❌ Finance is denied |

**A gold dynamic table is not yet a data product.** The data is ready; the promise to the consumer is missing. In **Lab 1** you add the contract and the quality checks. In **Labs 2 and 3** you make it findable and give Finance governed access.

## SAP example

| Snowflake in this lab | SAP counterpart |
| --- | --- |
| `S4_Z*_DP_DELTA_SHARING_V1` (bronze) | SAP BDC data product shared through BDC Connect |
| Domain database owned by a role | Datasphere space owned by a business team |
| Silver views | Team-internal CDS views or a BW propagation layer |
| Gold dynamic table | A released, persisted consumption model, not yet published to others |
| `WS_LEGACY_BI_DB` | A central BW query built across other teams' data |

# Lab 6 prompt for Cortex Code

Copy everything inside the box into Cortex Code (**CoCo** in Snowsight) in one go. Make sure your session role is `WS_PROCUREMENT_PROVIDER` and the warehouse is `WS_DM_WH`.

```text
You are helping the Procurement domain build a new data product on Snowflake.
Do not run anything that creates, changes or drops objects, not even as a compile check.
Only read data and draft code and text. In the contracts/ folder, read only TEMPLATE.yaml:
the other files there are answers for other products.

Goal: a data product DP_MATERIAL_RISK_V1 that shows, for every SAP material, how much of
its open purchase order value sits with high-risk suppliers, so that buyers can see
which materials need a second source first.

Inputs you may use (read them to learn their columns):
- WS_PROCUREMENT_DB.SILVER.SV_MATERIAL         (SAP material master)
- WS_PROCUREMENT_DB.SILVER.SV_PURCHASE_ORDER   (SAP purchase orders; IS_OPEN marks open orders)
- "ORGDATACLOUD$INTERNAL$DP_SUPPLIER_RISK_V1".GOLD.DP_SUPPLIER_RISK_V1
  (the Risk domain's product, read through its listing; IS_HIGH_RISK marks HIGH or CRITICAL suppliers)
Do not use any S4_Z* database or any other domain's database directly.

Please draft three things:

1. The SQL for a dynamic table WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1 with
   TARGET_LAG = '1 day', WAREHOUSE = WS_DM_WH, REFRESH_MODE = FULL. Wrap the listing input
   in DYNAMIC_TABLE_REFRESH_BOUNDARY(...). One row per material that has purchase orders,
   with columns MATERIAL_ID, MATERIAL_DESCRIPTION, CRITICALITY_SCORE, SUPPLIER_COUNT,
   HIGH_RISK_SUPPLIER_COUNT, OPEN_ORDER_VALUE, HIGH_RISK_OPEN_VALUE, IS_AT_RISK.

2. A data contract in YAML that follows the file contracts/TEMPLATE.yaml in the Git
   repository WS_DM_KIT.PUBLIC.DATAMESH_WS: product, business purpose, ownership (domain
   PROCUREMENT, owner role WS_PROCUREMENT_PROVIDER), semantics, granularity, quality,
   freshness, governance, consumption with one description per column.

3. Two data quality checks as ALTER DYNAMIC TABLE ... ADD DATA METRIC FUNCTION statements
   with expectations: MATERIAL_ID is unique and MATERIAL_ID is never null.

Explain in two sentences why this belongs to Procurement and not to Risk.
```

**What to expect:** Cortex Code answers in a few minutes. Its wording, column order and SQL style differ from run to run, and it may ask a follow-up question or read the inputs first. That is normal. Do not run its SQL. Review it with `labs/lab6_checklist.md`, then run `labs/lab6_solution.sql`.

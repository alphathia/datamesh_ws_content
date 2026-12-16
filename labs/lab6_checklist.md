# Lab 6 review checklist: is Cortex Code's draft a data product?

Review the draft as its **owner**. Each row is one of the eight questions of the contract template (`contracts/TEMPLATE.yaml`), plus the build rules from Labs 1 to 3. Tick **Yes** only if you can point to the line in the draft. The reference answers are `contracts/dp_material_risk_v1.yaml` and `labs/lab6_solution.sql`.

| # | Template question | Look for in the draft | Yes / No |
| --- | --- | --- | --- |
| 1 | **Business purpose:** what business problem does it address? | One or two sentences a buyer understands ("which materials need a second source"), not a description of the SQL | |
| 2 | **Ownership:** who is accountable? | Domain `PROCUREMENT`, owner role `WS_PROCUREMENT_PROVIDER`, a named product owner and a steward contact (a placeholder is fine, but it must be flagged) | |
| 3 | **Semantics:** what do the terms and measures mean? | "Open purchase order", "high-risk supplier" and "material at risk" defined in words; `HIGH_RISK_OPEN_VALUE` defined as a measure | |
| 4 | **Granularity:** what does each record represent? | "One row per material that has purchase orders"; primary key `MATERIAL_ID` | |
| 5 | **Quality:** how does the owner validate it? | Schedule `TRIGGER_ON_CHANGES`; two blocking checks, `MATERIAL_ID` unique and not null, each as `ADD DATA METRIC FUNCTION ... EXPECTATION ... (VALUE = 0)` | |
| 6 | **Freshness:** how often is it updated? | `target_lag: 1 day`, and the same `TARGET_LAG = '1 day'` in the SQL | |
| 7 | **Governance:** who can discover and access it? | Not published yet (status `draft`); usage rights mention SAP data received through SAP BDC Connect | |
| 8 | **Consumption:** how can another team use it? | All 8 columns listed, each with a description; an example query | |
| 9 | **Build rule:** only gold is shared, inputs come from products | Reads only `SV_MATERIAL`, `SV_PURCHASE_ORDER` and the Risk **listing address**; no `S4_Z*` database and no `WS_RISK_DB` | |
| 10 | **Build rule:** shared dynamic tables | `DYNAMIC_TABLE_REFRESH_BOUNDARY(...)` around the listing input, and `REFRESH_MODE = FULL` | |

**Sanity check of the numbers.** After you run `labs/lab6_solution.sql`, the totals must agree with the workshop checkpoint:

```sql
SELECT SUM(OPEN_ORDER_VALUE) AS OPEN_VALUE, SUM(HIGH_RISK_OPEN_VALUE) AS HIGH_RISK_VALUE, COUNT_IF(IS_AT_RISK) AS MATERIALS_AT_RISK
FROM WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1;
-- Expected: 37057350.34 | 4939484.84 | 6   (the same 13.33% as Finance, seen by material)
```

**Verdict.** If rows 1 to 10 are all Yes, the draft is publishable after the owner fills in the placeholders. If any row is No, the AI saved time but the owner is not done. That is the point of the lab: **Cortex Code drafts, the owner decides.**

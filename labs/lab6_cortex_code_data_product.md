# Lab 6: Self-Service Data Platform with Cortex Code

**Time:** 15 minutes. **You act as:** the Procurement domain (`WS_PROCUREMENT_PROVIDER`).

**By the end you can say:**
- "Self-service means a domain team can build a compliant product without waiting for central IT."
- "Cortex Code drafts the product, contract and checks from a prompt, but the owner still reviews it against the standard."

> [!IMPORTANT]
> **AI output varies.** Cortex Code is an AI assistant. Its answer differs from run to run in wording, column order and SQL style. It may take a few minutes, ask you to approve read-only queries, or ask a question back. That is expected. You never run its SQL in this lab: you **review** it, then run the reference solution. If Cortex Code is slow or unavailable, go straight to Step 4.

> [!NOTE]
> All data is synthetic. Labs 1 and 2 must be complete.

---

## Architecture decision: who builds the next data product?

> **Question.** Buyers want to know which **materials** depend on high-risk suppliers. Who builds that product, and how fast?
>
> | Option | Choose it when |
> | --- | --- |
> | **Central data team builds it** | The product spans many domains and no domain can own it. Expect a queue |
> | **The domain builds it by hand** | The domain has engineers who know Snowflake and the standards |
> | **The domain builds it with Cortex Code** | The domain knows the business question and its data; the AI drafts the SQL, contract and checks against the standard; the owner reviews |
>
> **Rule of thumb:** the platform and the standard are central; building is self-service. An AI assistant shortens the build, not the owner's responsibility.

## One Snowflake term

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Cortex Code** (**CoCo** in Snowsight) | Snowflake's AI coding assistant. It can read your objects and files, run read-only queries you approve, and draft SQL and documents | Like SAP Joule for developers, but working directly on your Snowflake data and repository |

---

## Step 1: Prompt Cortex Code (4 minutes)

1. Switch the session role to **WS_PROCUREMENT_PROVIDER** (click your name at the bottom left > **Switch role**).
2. Click **CoCo** at the top left, next to **Home**. Close the welcome box. Leave the mode at **Manual**, so Cortex Code asks before it runs anything.
3. Open `labs/lab6_prompt.md` in your Git workspace, copy the text in the box and paste it into the prompt field. Send it.
4. When Cortex Code asks **Run this command?**, read the command:
   - `SELECT`, `LIST`, `LS`, `DESCRIBE` or `SHOW`: these only read. Click **Allow**.
   - `CREATE`, `ALTER`, `DROP`, `INSERT` or anything you do not understand: click **Deny**. The prompt asked it not to change anything.

## Step 2: Read the draft (3 minutes)

When it says **Finished working**, scroll through the answer. You should find:
1. The SQL for the dynamic table `DP_MATERIAL_RISK_V1`.
2. A YAML contract following `contracts/TEMPLATE.yaml`.
3. The quality checks.
4. Two sentences on why Procurement owns it.

Good drafts also list their **assumptions**, for example "a supplier missing from the Risk product counts as not high-risk". Read those carefully: an assumption is a business decision, and the owner makes it, not the AI.

## Step 3: Review it against the standard (4 minutes)

Open `labs/lab6_checklist.md`. Go through the ten rows and tick **Yes** or **No** for the draft. Rows 1 to 8 are the eight questions of the contract template from Lab 1; rows 9 and 10 are the build rules from Labs 2 and 3.

Typical findings:
- Placeholders for the product owner or steward contact.
- A different reading of "open" or "supplier count".
- The checks written correctly, but with Cortex Code noting it could not verify the syntax.

## Step 4: Run the reference solution (3 minutes)

Switch the session role to **ACCOUNTADMIN**, open `labs/lab6_solution.sql` and **Run All**. It:
- **A.** lets Risk pre-approve Procurement on the supplier risk listing;
- **B.** builds the dynamic table;
- **C.** registers the contract, sets comments, tags, steward contact and quality checks;
- **D.** runs `CHECK_PRODUCT`.

**Expected last result:** 10 rows, all **PASS**. Then run the sanity check at the end of the checklist: `37057350.34 | 4939484.84 | 6`. These are the same high-risk open orders behind Finance's 13.33%, now seen by material.

## Step 5: Look at the answer (1 minute)

```sql
USE ROLE WS_PROCUREMENT_PROVIDER;
USE SECONDARY ROLES NONE;
SELECT MATERIAL_ID, MATERIAL_DESCRIPTION, CRITICALITY_SCORE, HIGH_RISK_SUPPLIER_COUNT, HIGH_RISK_OPEN_VALUE
FROM WS_PROCUREMENT_DB.GOLD.DP_MATERIAL_RISK_V1
WHERE IS_AT_RISK ORDER BY HIGH_RISK_OPEN_VALUE DESC;
```

Six materials. The top one is **M-3002 Lithium Carbonate Battery Grade**, criticality 0.95, with about 1.85 million of open orders at two high-risk suppliers. That is the buyer's first call for a second source.

---

## SAP example: AI-assisted products on SAP data

| Situation | Decision |
| --- | --- |
| A domain wants a new product on SAP data it already owns | Self-service with Cortex Code, on silver views and published products, reviewed against the contract template |
| The draft reads SAP bronze tables (`S4_Z*`) directly | Reject it. Products are built on the domain's silver layer or on other products, never on another domain's raw data |
| The draft needs another domain's data | Consume that domain's product through its listing and request access if needed (Lab 3), as this draft does with supplier risk |
| The product will be shared outside the company | The same review, plus the SAP usage-rights question from the External Sharing demo. The AI cannot answer that for you |

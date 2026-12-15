# Pre-work guide: prepare your Snowflake account

**Time:** about 60 minutes, at your own pace, before the workshop.
**You need:** a web browser and an email address. You install nothing.

> [!CAUTION]
> **Disclaimer:** all data in this workshop is **synthetic and for demonstration only**. Company names (for example Albemarle Corp, BYD Battery or Queensland Minerals) are used for illustration. The vendors, purchase orders, trade records, contracts, risk scores and predicted links are invented and **don't describe any real company, relationship or risk**. Don't use them for business decisions.

## What you will do

| Step | What | Time |
| --- | --- | --- |
| 1 | Sign up for a Snowflake trial account | 10 min |
| 2 | Sign in and switch to the administrator role | 5 min |
| 3 | Connect Snowflake to the workshop repository (paste one file) | 5 min |
| 4 | Create a Git workspace with all the workshop files | 5 min |
| 5 | Run the setup script | 5 min |
| 6 | Switch on internal sharing (open one screen, then cancel) | 3 min |
| 7 | Run the readiness check | 5 min |
| 8 | Read "What you just built" | 10 min |

At every **CHECKPOINT**, compare what you see with the expected result before you continue. Every script is safe to run again. If something does not match, look at [If something goes wrong](#if-something-goes-wrong) at the end.

### A few words you will meet

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Snowsight** | Snowflake's web interface. Everything in this workshop happens there. | SAP Fiori launchpad |
| **Account** | Your own Snowflake environment, with its own data, users and settings. | An SAP system / client |
| **Role** | A named set of privileges. You act as one role at a time; objects belong to roles, not to people. | A PFCG role |
| **Warehouse** | Compute that runs your queries. It starts when needed and suspends itself when idle, so it only costs while it works. | An application server work process, rented by the minute |
| **Database, schema** | Containers for tables and views: a database holds schemas, a schema holds tables. | A database schema / a package of CDS views |
| **Workspace** | A place in Snowsight where you open and run SQL files. | The ABAP editor, for SQL |

---

## Step 1: Sign up for a Snowflake trial account (10 minutes)

1. Open **https://signup.snowflake.com/** and fill in your details.
2. When asked, choose exactly:

   | Setting | Choose |
   | --- | --- |
   | Edition | **Enterprise** |
   | Cloud provider | **Amazon Web Services (AWS)** |
   | Region | **Asia Pacific (Singapore)** |

   > **Use exactly these settings.** The workshop was tested on a Snowflake trial account, Enterprise edition, on AWS in the Asia Pacific (Singapore) region. Some features used later (data quality checks, internal sharing, Cortex Code) depend on the edition and region.

3. Open the activation email from Snowflake and click the link. Choose a username and password. Keep them; you need them on the day.

The trial is free for 30 days and comes with free credits. The workshop uses a small fraction of them.

## Step 2: Sign in and switch to the administrator role (5 minutes)

1. Sign in at the link in the activation email. You land on the Snowsight home page.
2. At the bottom left, click your name, then **Switch role**, and choose **ACCOUNTADMIN**.

`ACCOUNTADMIN` is the most powerful role in the account. You need it to set up the workshop. During the labs you will act as narrower roles, one per business domain.

## Step 3: Connect Snowflake to the workshop repository (5 minutes)

The workshop files live in a public GitHub repository. This step lets Snowflake read it. It is the only file you copy and paste by hand.

1. In a new browser tab, open
   **https://raw.githubusercontent.com/alphathia/datamesh_ws_content/main/snowsight/00_bootstrap.sql**
   Click on the page, press **Ctrl + A** (Mac: **Cmd + A**) to select everything, then **Ctrl + C** (Mac: **Cmd + C**) to copy.
2. Back in Snowsight, click **Workspaces** in the left navigation. Do not create a new workspace: with **My Workspace** selected, click **+ Add new** > **SQL File**.
3. Paste the text. Check that the role shown above the editor is **ACCOUNTADMIN**.
4. Click **Run All** (the arrow's drop-down next to Run, or **Ctrl + Shift + Enter**; Mac: **Cmd + Shift + Enter**).

**CHECKPOINT 3.** The last result has **4 rows**, ending in `s4custom_billofmaterials.csv`, `s4custom_materials.csv`, `s4custom_purchase_orders.csv` and `s4custom_vendors.csv`.

What happened: Snowflake created an **API integration** `WS_DM_GITHUB` (permission to call GitHub, read only) and a **Git repository** object `WS_DM_KIT.PUBLIC.DATAMESH_WS`, a read-only copy of the workshop repository inside your account.

## Step 4: Create your Git workspace (5 minutes)

A Git workspace shows every workshop file in Snowsight, so you can open and run them without copying anything.

1. In the left navigation, click **Workspaces**.
2. Click the small **+** to the right of the *Workspaces / Databases* tabs (not the grey **+ Add new** button). Under *Create new*, choose **Git workspace**. Do not choose *Private workspace* or *Shared workspace*.
3. Fill in the dialog:

   | Field | Value |
   | --- | --- |
   | Repository URL | `https://github.com/alphathia/datamesh_ws_content.git` |
   | Workspace name | `datamesh_ws` |
   | API integration | `WS_DM_GITHUB` |
   | Authentication | **Public repository** |

4. Click **Create**.

**CHECKPOINT 4.**
- The workspace selector shows **datamesh_ws**.
- The file list shows the folders `data`, `docs`, `labs`, `snowsight` and `sql`.

> **Shortcut.** Instead of steps 1 to 4, paste this into the browser's address bar. Replace `<org>` and `<account>` with the two parts after `app.snowflake.com/` in your current Snowsight address:
>
> `https://app.snowflake.com/<org>/<account>/#/workspaces?action=create_workspace_from_git_repo&remoteUrl=https%3A%2F%2Fgithub.com%2Falphathia%2Fdatamesh_ws_content.git&workspaceName=datamesh_ws&apiIntegration=WS_DM_GITHUB&authType=NONE`

The workspace is read-only towards GitHub: you can open, edit and run files, but you cannot change the public repository. That is fine.

## Step 5: Run the setup script (5 minutes)

1. In **datamesh_ws**, open `snowsight/01_setup.sql`.
2. Check that the role above the editor is **ACCOUNTADMIN**.
3. Click **Run All**. It takes about 1 to 3 minutes.

**CHECKPOINT 5.** The last result has **9 rows**, every RESULT = **PASS**:

| NO | ITEM | EXPECTED |
| --- | --- | --- |
| 1 | Domain roles | 4 |
| 2 | SAP bronze rows (4 tables) | 219 |
| 3 | External bronze rows (6 tables) | 648 |
| 4 | Silver views (Procurement + Risk) | 6 |
| 5 | DP_SUPPLIER_MASTER_V1 rows | 50 |
| 6 | DP_OPEN_PURCHASE_ORDERS_V1 rows | 35 |
| 7 | DP_SUPPLIER_RISK_V1 rows | 50 |
| 8 | Legacy VW_SUPPLIER_RISK rows | 50 |
| 9 | Governance standards library objects | 8 |

You don't need to read the setup scripts now. During the workshop the instructor tours what they built.

## Step 6: Switch on internal sharing (3 minutes)

In Labs 2 and 3 you publish data products to other teams in your organisation. Snowflake needs an organisation profile called `INTERNAL` for that, and on a new trial account it may only appear after the listing screen has been opened once. This step opens it, without creating anything.

1. In the left navigation, click **Data sharing** > **Internal sharing**.
2. Click **Create listing**.
3. In the window that opens, click **Cancel** (or close it). Don't fill anything in and don't publish anything.

The readiness check in the next step confirms that the profile exists. If its row `R15` fails, wait one minute and run the check again.

## Step 7: Run the readiness check (5 minutes)

1. In **datamesh_ws**, open `sql/validation/readiness_check.sql`.
2. Role **ACCOUNTADMIN**, then **Run All**. It takes about 15 seconds. It changes nothing.

**CHECKPOINT 7.** One table. The first row reads

| CHECK_ID | CHECK_NAME | EXPECTED | ACTUAL | RESULT |
| --- | --- | --- | --- | --- |
| R00 | OVERALL | READY | READY | **PASS** |

followed by 22 rows (R01 to R22), every RESULT = **PASS**. Row R12 is the number the workshop is about: **13.33%** of open purchase order value sits with high-risk suppliers.

If OVERALL says **NOT READY**, its FIX column names the **root cause** row (for example `Root cause: R10`). Do what that row's FIX column says, then run the check again. Other FAIL rows that say `NOT TESTED ... (see Rxx)` only follow from the root cause and clear themselves once it is fixed. **You are ready when OVERALL is READY.** Take a screenshot of it; your instructor may ask for it.

## Step 8: What you just built (10 minutes reading)

The workshop simulates one company with three business domains and one governance team, all in your single account. Each domain is a **role** that owns a **database**.

```
 SAP Business Data Cloud (simulated)        Raw external data
┌─────────────────────────────────────┐    ┌──────────────────────────────┐
│ BRONZE  S4_Z*_DP_DELTA_SHARING_V1   │    │ BRONZE  WS_RISK_DB.BRONZE    │
│ vendors, materials, POs, BOM        │    │ trade, regions, contracts,   │
└─────────────────────────────────────┘    │ risk scores                  │
                                           └──────────────────────────────┘
                 │                                      │
 Procurement domain                         Risk domain
 (WS_PROCUREMENT_PROVIDER)                  (WS_RISK_PROVIDER)
┌─────────────────────────────────────┐    ┌──────────────────────────────┐
│ SILVER  private views               │    │ SILVER  private views        │
│ GOLD    DP_SUPPLIER_MASTER_V1       │    │ GOLD    DP_SUPPLIER_RISK_V1  │
│         DP_OPEN_PURCHASE_ORDERS_V1  │    └──────────────────────────────┘
└─────────────────────────────────────┘

 Finance domain (WS_FINANCE_CONSUMER): WS_FINANCE_DB, empty for now.
 Governance (WS_DATA_GOVERNOR): WS_GOVERNANCE_DB, tags that label every domain.
```

| Layer | What it is here | Rule |
| --- | --- | --- |
| **Bronze** | The four SAP data product databases, plus the raw external data the Risk team receives | Read-only, used in place, never copied |
| **Silver** | Views inside each domain that clean up names and types and add business fields | Private to the domain, never shared |
| **Gold** | **Dynamic tables**: tables that keep themselves up to date from silver | The only layer other teams can ever reach |

**About the SAP databases.** In a real landscape, SAP Business Data Cloud shares its data products into Snowflake without copying them (zero copy). A trial account cannot connect to SAP, so the setup recreated those databases with the **same names** as the real SAP data products, filled with a synthetic snapshot.

**Right now Finance can see nothing.** That is deliberate: the business question is how Finance can measure supplier risk exposure *without* access to Procurement's SAP data. You solve it in the labs.

---

## If something goes wrong

| Problem | What to do |
| --- | --- |
| `Insufficient privileges` or `does not exist or not authorized` while running a script | Check that the role above the editor is **ACCOUNTADMIN**, then run the file again |
| Step 3: no **+ Add new** button, or no **Workspaces** in the navigation | Your account may show **Projects** > **Workspaces**. Use that |
| Step 4: `WS_DM_GITHUB` is not in the API integration list | Run Step 3 first. Set your user role (bottom left: your name > Switch role) to **ACCOUNTADMIN** and open the dialog again |
| Step 4: "Repository not found" | Check the URL: `https://github.com/alphathia/datamesh_ws_content.git` |
| Step 5: `Git repository ... does not exist` | Run Step 3 first |
| Step 5: a row says FAIL | Run `snowsight/01_setup.sql` again. It is safe to run as often as you like |
| Step 7: row R15 (`INTERNAL`) fails | Repeat Step 6, wait one minute, then run the check again |
| Step 7: any other FAIL | Find the root cause named in row R00 and do what that row's FIX column says. If it still fails, bring a screenshot of the result to the workshop |

## After the workshop: remove everything

1. In **datamesh_ws**, open `snowsight/99_remove_setup.sql`. Role **ACCOUNTADMIN**, **Run All**.
   **Expected:** 7 rows, every RESULT = **REMOVED**.
2. Delete the workspace: **Workspaces**, open the workspace selector, click **...** next to `datamesh_ws`, then **Delete**.

This removes only what the workshop created.

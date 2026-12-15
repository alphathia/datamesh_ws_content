# Lab 4: Snowflake Marketplace and Consumer Hub

**Time:** 15 minutes. **You act as:** the platform administrator (`ACCOUNTADMIN`), getting an external product for the Risk domain (`WS_RISK_PROVIDER`).

**By the end you can say:**
- "I acquire an external data product when someone else already maintains it better than I could build it."
- "Snowflake Marketplace is where I find external products; Consumer Hub is where I manage what I have acquired."

> [!NOTE]
> All workshop data is synthetic. The Marketplace dataset in this lab is real public-domain data (World Bank and others), published by Snowflake. Labs 1 to 3 should be complete, but this lab only needs the setup.

---

## Architecture decision: build it, or acquire it?

> **Question.** Risk's model scores each supplier. Risk now wants country context: how politically stable is each supplier's country? Should Risk build that data or acquire it?
>
> | Option | Choose it when |
> | --- | --- |
> | **Build it** in your own domain | The data comes from your own systems (SAP, your own models), or nobody outside can provide it |
> | **Use an internal product** (Lab 3) | Another domain in your organisation already publishes it |
> | **Acquire from Snowflake Marketplace** | A third party already maintains it, keeps it fresh, and publishes it as a listing. Many are free; some are paid or **by request** |
> | **Private listing from a partner** (External Sharing demo) | A specific partner shares data with you under an agreement |
>
> **Rule of thumb:** do not build what someone else maintains better. Political stability scores per country are a textbook case: the World Bank produces them, and Snowflake publishes them ready to query.

## Three Snowflake terms

| Term | Meaning | SAP comparison |
| --- | --- | --- |
| **Snowflake Marketplace** | The public catalogue of data products from Snowflake and third parties, across organisations | Like SAP Store or SAP Business Accelerator Hub for content, but the data is queried live, not installed |
| **Get** | Accepting a listing's terms and mounting it as a **read-only database** in your account. Nothing is copied and you pay no storage | Like subscribing to an external feed rather than loading a file |
| **Consumer Hub** | The page that lists everything your account has acquired from the Marketplace, with its status | Like the subscriptions overview of a cloud service |

---

## Step 1: Find a product (3 minutes)

Session role: **ACCOUNTADMIN** (click your name at the bottom left > **Switch role**).

1. **Marketplace** > **Snowflake Marketplace** > **Listings** tab. The filter *Your Region - Asia Pacific (Singapore)* is already set: you see only products you can get in your region.
2. Search for `supplier risk`. Look at what is offered: company risk scores, supply-chain relationships, shipping and port data, commodity prices. Note the labels **Free**, **Free to try** and **By request**, and **Instantly accessible**.
3. Open **Snowflake Curated Data (Free)**.

## Step 2: Judge it before you get it (3 minutes)

Read the listing as a consumer, the same way you read an internal listing in Lab 3:

| Question | Where on the page | Answer here |
| --- | --- | --- |
| Who provides it? | Under the title | Snowflake Curated Data Products |
| What does it cost? | Under the title | **Free**, Unlimited Access |
| Is it in my region? | **Cloud Region Availability** (right) | AWS Asia Pacific (Singapore), your region |
| How fresh is it? | **Refreshes** and the description | Quarterly; the free tier has a three-month lag |
| What may I do with it? | **Legal Terms** (right) | Custom terms of the provider: read them before you click Get |
| What does it contain? | **Data dictionary** | 370+ objects, among them `WORLD_BANK_TIMESERIES` |

This is the external equivalent of a data contract. You did not write it; you decide whether to accept it.

## Step 3: Get it (2 minutes)

1. Click **Get**. The dialog shows **Get it for Free**, *Ready to Query* and *No Storage Cost*.
2. Open **Options**:
   - **Database name**: `WS_EXT_CURATED_DATA`. The `WS_` prefix lets the clean-up script remove it later.
   - **Which roles, in addition to ACCOUNTADMIN, can access this database?** Select `WS_RISK_PROVIDER` only.
3. Read **Listing Terms & Acknowledgements** at the bottom. By clicking Get you agree to the provider's terms, and Snowflake shares your company name, account name, your name and email address with the provider.
4. Click **Get**. After a few seconds: **Ready to Use**, `WS_EXT_CURATED_DATA`. Click **Done**.

The platform team got the product, but only the domain that needs it can use it. The domain role decides; the administrator only performs the click.

## Step 4: Manage it in Consumer Hub (2 minutes)

1. **Marketplace** > **Consumer Hub**.
2. **Your orders** > **Active orders** lists *Snowflake Curated Data (Free)*: status **Active**, origin **Public Marketplace**.
3. Note the other tabs: **Private offers** (paid offers made to you) and **Contact sales requests**. The note at the top says direct shares and private listings shared with you are under **Data sharing** > **External sharing**: that is the External Sharing demo.

## Step 5: Use it, read-only (4 minutes)

Open `labs/lab4_solution.sql`, role **ACCOUNTADMIN** in the editor, **Run All**. It acts as Risk with secondary roles off. Look at the result of section C:

| COUNTRY_CODE | SUPPLIERS | HIGH_RISK_SUPPLIERS | WB_POLITICAL_STABILITY_0_100 |
| --- | --- | --- | --- |
| COD | 4 | 4 | lowest (28.3 in the 2025 data) |
| ... | ... | ... | ... |
| AUS | 2 | 2 | high (79.3) |
| ... | ... | ... | ... |

9 countries, 50 suppliers. The World Bank values change once a year; the pattern is what matters:
- In the **Democratic Republic of the Congo** (COD), the country is the least stable and every supplier is high risk: country context supports Risk's model.
- In **Australia** (AUS), the country is stable, yet both suppliers are high risk: their risk is about the company, not the country. External data adds context; it does not replace Risk's model.

The join needed no mapping table: the provider keys countries as `country/<ISO code>`, the same three-letter code as our supplier data. Always check the key format before you acquire.

Sections D and E prove two things:
- **D:** Finance cannot even see `WS_EXT_CURATED_DATA`. Only the roles you chose in Step 3 can.
- **E:** the checkpoint is still **13.33**. Nothing was written; the product was only mounted and read.

---

## SAP example: external data next to SAP data

| Situation | Decision |
| --- | --- |
| Country or market context for SAP vendors (stability, sanctions, trade flows) | Acquire it from the Marketplace and join it on the country key. Do not build it and do not load it into SAP |
| Company-level supplier risk scores (third-party risk providers) | Acquire if the provider covers your suppliers; try it first with a free or sample listing |
| The SAP vendor master itself | Never from the Marketplace: it comes from SAP, through SAP BDC Connect, under SAP's governance |
| Joining external data to SAP data | Check the key first. SAP stores the vendor country in field `LAND1` (usually ISO two-letter codes); our snapshot uses three-letter codes |
| Passing an acquired dataset on to another company | Not allowed by default: the provider's terms decide, just as SAP's usage rights decide for SAP data |

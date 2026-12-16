# Data Mesh and Data Products on Snowflake with SAP Business Data Cloud

Workshop, Part 1 of 3. Part 2 covers semantic models and semantic views; Part 3 covers ontology and AI agents.

> [!CAUTION]
> **Disclaimer:** all data in this workshop is **synthetic and for demonstration only**. Company names (for example Albemarle Corp, BYD Battery or Queensland Minerals) are used for illustration. The vendors, purchase orders, trade records, contracts, risk scores and predicted links are invented and **don't describe any real company, relationship or risk**. Don't use them for business decisions.

## The business challenge

Finance must measure how much open purchase order value is exposed to high-risk suppliers, without unrestricted access to Procurement's SAP data. In this workshop, SAP Business Data Cloud (BDC) supplies source-aligned data products (the system of record), and the Procurement, Risk and Finance domains build consumer-aligned data products on Snowflake (the system of context).

## Before the workshop (about 60 minutes, browser only)

Follow **[docs/PREWORK_GUIDE.md](docs/PREWORK_GUIDE.md)**. You will:

1. Sign up for a Snowflake trial account (Enterprise edition, AWS, Asia Pacific (Singapore)).
2. Connect Snowsight to this repository and create a Git workspace.
3. Run one setup script.
4. Run the readiness check and confirm that every row passes.

## Labs

| Lab | Guide |
| --- | --- |
| 0 | [Readiness check and tour of the domain foundation](labs/lab0_readiness_and_foundation.md) |
| 1 | [Data as a Product](labs/lab1_data_as_a_product.md) |
| 2 | [Internal Sharing](labs/lab2_internal_sharing.md) |
| 3 | [Internal Marketplace](labs/lab3_internal_marketplace.md) |
| 4 | [Snowflake Marketplace and Consumer Hub](labs/lab4_marketplace_consumer_hub.md) |
| 5 | [Federated Governance with Horizon Catalog](labs/lab5_federated_governance.md) |
| 6 | [Self-Service Data Platform with Cortex Code](labs/lab6_cortex_code_data_product.md) |

## Clean up

Run `snowsight/99_remove_setup.sql` from your Git workspace, then delete the workspace. Details are at the end of the pre-work guide.

## Repository layout

| Folder | Contents |
| --- | --- |
| `data/sap/` | SAP BDC data product snapshot: vendors, materials, purchase orders, bill of materials |
| `data/external/` | External risk data: trade, regions, contracts, precomputed risk scores |
| `snowsight/` | The scripts you run in Snowsight: bootstrap, setup, remove |
| `sql/setup/` | The setup steps that `snowsight/01_setup.sql` runs |
| `sql/validation/` | The readiness check |
| `sql/teardown/` | The removal steps |
| `labs/` | Lab guides |
| `docs/` | Pre-work guide and supporting documents |

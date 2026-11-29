# Cloud Retail Data Lake & Data Warehouse

End-to-end data engineering project on Microsoft Azure. The Olist Brazilian e-commerce dataset lands as raw CSV files in an ADLS Gen2 data lake, is profiled and transformed into a governed Silver layer with PySpark on Azure Synapse Analytics, and is prepared for a Gold dimensional model.

Team project (DEPI), 6 members. Work in progress.

## Architecture

![Architecture diagram](docs/architecture_diagram.png)

- Storage: ADLS Gen2 account `stretaildatalake01` (hierarchical namespace on), container `retail-data`, resource group `rg-retail-data-platform` (Poland Central).
- Zones: `01-raw` (Bronze, CSVs exactly as received), `02-processed` (Silver, parquet), `04-quarantine` (rejected records with reason codes), `05-audit` (profiling, reconciliation and data-quality results).
- Compute: Azure Synapse Analytics workspace `synapse-retail-mwd`, Spark pool `sparkretail` (Small, auto-pause after 5 minutes).
- Access: the Synapse workspace managed identity holds Storage Blob Data Contributor on the container. No account keys or SAS tokens are stored in this repository.

## Repository layout

```
data/sample/                        first 100 rows of each source CSV (local testing only)
data/README.md                      source files and expected row counts
docs/data/                          data contract, data dictionary, source schema, profiling report, Silver data contract
docs/screenshots/                   run evidence
docs/run_results/                   notebook run evidence and README (00-03)
docs/security.md                    security overview (verified Azure settings)
notebooks/                          Synapse notebooks (see below)
pipelines/ingestion/                ingestion validation script and JSON run logs
pipelines/pipeline_documentation.md ingestion design, deviations and open items
sql/                                reserved
```

## Dataset

Olist Brazilian E-Commerce Public Dataset (Kaggle): 9 CSV files, about 100k orders (2016-2018). License CC BY-NC-SA 4.0. The full files are not in this repository; they come from Kaggle and live in `01-raw/`. File list and expected row counts: `data/README.md`.

## Silver layer (notebooks 01-03)

Run in order on the Synapse Spark pool. Each notebook starts with a Parameters cell: set `BATCH_DATE` (current batch `2026-01-01`) and `ABFSS_ACCOUNT` there, nowhere else.

- `01_data_profiling.ipynb` (merged v1.0): Part 1 profiles every active entity in `01-raw` against the Silver data contract (row counts, nulls, distinct keys) and writes results to `05-audit`. Part 2 preserves the original local pandas profiling that produced `docs/data/data_profiling_report.md`.
- `02_bronze_to_silver.ipynb` (v1.7): Bronze to Silver. Applies the contract renames (`product_name_lenght` to `product_name_length`, `product_description_lenght` to `product_description_length`), typing, deduplication and rule-based rejection with reason codes. Clean records go to `02-processed/<group>/<entity>/batch_date=<batch>`, rejects to `04-quarantine` with a `reject_reason` column.
- `03_data_quality.ipynb` (v1.7): runs the data-quality checks defined in the contract (uniqueness, referential integrity with documented sentinel exclusions, value ranges, reconciliation against the profiling baseline) and writes PASS/FAIL/WARN results to `05-audit/data_quality`. The notebook stops on any FAIL.

Silver conventions (`docs/data/silver_data_contract_en.md`, v1.5):

- Grain of the fact tables is the order item. Dim_Customer is keyed on `customer_unique_id`. The stores dimension comes from sellers.
- IDs are never case-changed. Silver tables are partitioned by `batch_date`.
- 775 orders without items are kept in Silver `orders` (Gold excludes them).
- A missing product category becomes `unknown` (610 products at source).
- `geolocation` and `order_reviews` are pending team agreement, gated behind `ALLOW_PENDING`, and are not processed until decided.

Latest full run (2026-11-29, batch `2026-01-01`): all 7 active entities processed end to end, rejected = 0 everywhere, all data-quality checks PASS, one WARN (9 zero-value payments in `order_payments`). Run evidence with screenshots: `docs/run_results/README.md`.

## Ingestion validation

`pipelines/ingestion/validate_ingestion.py` verifies that the 9 CSV files arrived in `01-raw` complete: per-file row counts against `data/README.md`, with statuses SUCCESS, MISMATCH or FAILED, and a JSON log per run (`pipelines/ingestion/ingestion_log_*.json`). It runs locally against the original CSVs or in cloud mode against ADLS Gen2 (SAS token from an environment variable, or an Azure login with Storage Blob Data Reader; never a token in code). Details: `pipelines/pipeline_documentation.md`.

## Security and cost

- No secrets in this repository: no SAS tokens, account keys or connection strings. Cloud access runs through the Synapse managed identity; the local validation script reads credentials from environment variables.
- Full security overview, verified Azure settings and recommended hardening: `docs/security.md`.
- Budget alert `retail-budget` (20 USD/month) is configured on the subscription. An alert notifies but does not cap spend, so Cost Management should be checked while Spark work runs.
- The Spark pool auto-pauses after 5 idle minutes to limit vCore-hour billing.

## Status

Bronze and Silver are complete and validated. Gold dimensional modeling is next.

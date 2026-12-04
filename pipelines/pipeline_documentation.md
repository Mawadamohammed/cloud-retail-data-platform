# Ingestion Documentation

**Owner:** Member 2, Data Sources & Ingestion
**Branch:** `feature/ingestion`

## 1. Purpose

This document describes how the raw Olist data reaches the Bronze layer and how we verify that it arrived complete and unchanged. Bronze keeps the data exactly as received from the source: no cleaning, no type changes, no renaming.

## 2. Data source

| Item | Value |
|---|---|
| Dataset | Olist Brazilian E-Commerce Public Dataset |
| Link | https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce |
| License | CC BY-NC-SA 4.0 (verify on the Kaggle page) |
| Format | 9 CSV files |
| Details | `data/README.md`, `docs/data/data_contract.md` |

## 3. Bronze location

- Storage account: `stretaildatalake01` (ADLS Gen2)
- Container: `retail-data`
- Folders: `01-raw/<group>/` (sales, products, customers, stores, pending). Full mapping in `docs/data/data_contract.md`, section 6.
- Path pattern: `abfss://retail-data@stretaildatalake01.dfs.core.windows.net/01-raw/<group>/<file>.csv`
- Next layers: `02-processed/` (Silver), `03-curated/` (Gold, published), `04-quarantine/`, `05-audit/`

Synapse reaches the storage through its Managed Identity. The validation script runs from a local machine and uses a SAS token or an Azure login. **No token is ever committed to GitHub or written in any file in this repository.**

## 4. Files and expected row counts

| File | Expected rows |
|---|---|
| olist_customers_dataset.csv | 99,441 |
| olist_geolocation_dataset.csv | 1,000,163 |
| olist_order_items_dataset.csv | 112,650 |
| olist_order_payments_dataset.csv | 103,886 |
| olist_order_reviews_dataset.csv | 99,224 |
| olist_orders_dataset.csv | 99,441 |
| olist_products_dataset.csv | 32,951 |
| olist_sellers_dataset.csv | 3,095 |
| product_category_name_translation.csv | 71 |

Expected counts come from the profiling of the original Kaggle files (`docs/data/data_profiling_report.md`).

## 5. How ingestion was done

The 9 files were downloaded from Kaggle and uploaded to `01-raw/<group>/` by Member 4, without modification. Member 2 verifies the upload with the validation script and the Synapse notebook (section 6) and records the result.

## 6. Validation

There are two validators: a local script and a Synapse notebook.

**Script:** `pipelines/ingestion/validate_ingestion.py`

For each of the 9 files the script reads the file, counts the rows, compares the count with the expected value, and writes a JSON log.

**Run locally** (on the original CSV files):

    python pipelines\ingestion\validate_ingestion.py --mode local --path <folder with the CSV files> --batch-date <YYYY-MM-DD>

**Run against Bronze on Azure:**

    pip install azure-storage-blob azure-identity
    $env:AZURE_SAS = "<token, shared privately>"     # or sign in with: az login
    python pipelines\ingestion\validate_ingestion.py --mode cloud --batch-date <YYYY-MM-DD>

The current batch is `2026-01-01`. The script exits with code 1 if any file is not `SUCCESS`.

**Statuses**

| Status | Meaning |
|---|---|
| SUCCESS | Row count equals the expected count |
| MISMATCH | Row count differs from the expected count |
| FAILED | The file could not be read (missing file, permissions, connection) |

**Notebook:** `notebooks/00_validate_ingestion.ipynb`

The notebook runs on the Synapse Spark pool and checks the 9 files in `01-raw`: each file is present, is not empty, has the expected row count, and has the columns listed in `docs/data/source_schema.md`. It writes a PASS/FAIL table to `05-audit/data_quality/ingestion_validation/batch_date=<batch>` and stops with an error if any check fails.

## 7. Ingestion log

Each run of the script writes `pipelines/ingestion/ingestion_log_<run_id>.json`, with one record per file:

| Field | Description |
|---|---|
| run_id | UTC timestamp of the run |
| file | File name |
| source | Data source |
| mode | `local` or `cloud` |
| expected_rows | Expected row count |
| actual_rows | Row count found |
| status | SUCCESS, MISMATCH or FAILED |
| checked_at_utc | Time of the check |
| batch_date | Batch key (`YYYY-MM-DD`), must equal `BATCH_DATE` in the Silver notebooks |
| group | Group folder under `01-raw/` |
| location | Path inside the container (cloud mode) |

## 8. Latest results

| Run | Mode | Files | Result |
|---|---|---|---|
| 20261123T151436Z | local (old script version) | 9 | 9 SUCCESS |
| 20261129T130437Z | local (new script) | 9 | 9 SUCCESS |
| notebook 00, 2026-11-29 18:13 UTC | cloud (`01-raw/`, Synapse) | 9 | 9 of 9 PASS |

The local runs confirm that the original files match the profiling numbers. The notebook run confirms that the files in Bronze match the original files: all 9 are present and not empty, all row counts equal the expected values, and all headers match `source_schema.md`. Evidence: the log files in `pipelines/ingestion/` and the screenshots `00_validation_summary.png`, `00_validation_checks.png` and `00_validation_session.png` in `docs/run_results/`.

## 9. Deviations from the original plan

| Plan | Actual | Reason / status |
|---|---|---|
| Ingestion Pipeline: Synapse Copy Data activity | Validation script and Synapse notebook | No Copy Data pipeline was built. Orchestrating all stages in one Synapse pipeline (Phase 7) is done: `pl_retail_end_to_end`, see section 12. Ingestion itself stays a manual upload followed by validation. |
| Upload by Member 2 | Upload by Member 4 | Agreed in the team. Member 2 verifies the upload. |
| Ingestion metadata in `05-audit/ingestion/` | Notebook results in `05-audit/data_quality/ingestion_validation/`, script logs in `pipelines/ingestion/` | The folder name differs from the plan. |

## 10. Known limitations

- The script verifies row counts only. The notebook also checks presence, size and headers. Neither compares file contents or checksums.
- Re-running the script or the notebook is safe: they only read data and never modify Bronze.
- `order_reviews` contains multi-line comments. The script reads it with pandas, which handles them correctly. When reading it in Spark, use `multiLine=True`.

## 11. Open items

- [x] Decided on 2026-12-04: the Phase 7 pipeline runs validation (notebook 00) but no ingestion step. Ingestion stays a manual upload followed by validation. See section 12.

## 12. Orchestration pipeline (Phase 7)

Added 2026-12-04. `pl_retail_end_to_end` in workspace `synapse-retail-mwd` runs the stages in order with On-success links: `00_validate_ingestion`, `02_bronze_to_silver`, `03_data_quality`, `04_silver_to_gold`, `05_gold_reconciliation_tests`, `06_business_insights`, `07_pipeline_health`. It is triggered by hand; there is no schedule.

- Parameters: `ENTITY = orders` and `BATCH_DATE = 2026-01-01` on notebooks 02 and 03, the only activities with a parameters cell. The other notebooks use their built-in defaults, which point at the same batch.
- Notebook 01 is not part of the pipeline. Its Part 2 is local pandas code, marked "Not for running on Synapse", that reads CSVs from a folder on a local machine; a pipeline runs the whole notebook, so 01 fails in pipeline mode with FileNotFoundError. Its profiling output for this batch already exists in `05-audit` from the manual full run.
- Spark settings on every activity: pool `sparkretail`, Small driver and executors (4 vCores, 28 GB), dynamic allocation with 1 to 2 executors.
- Re-running is safe: writes replace only the `batch_date` partition, and Gold is overwritten with deterministic keys (ADR 0003).

Runs so far:

| Run | Date | Result |
|---|---|---|
| `5054ed65` (first attempt) | 2026-12-04 | Failed at notebook 01 (Part 2 local pandas code, FileNotFoundError). 01 was removed from the pipeline afterwards. |
| `04a10cef-fd6e-4d24-8866-43ac9b012da1` | 2026-12-04 | Succeeded. All 7 activities: 00 3m33s, 02 1m48s, 03 1m48s, 04 2m4s, 05 2m4s, 06 1m33s, 07 1m34s (about 14.5 minutes end to end). |

Cost: the pipeline object itself costs nothing and there is no new always-on resource. The cost of a run is the Spark session time on `sparkretail`, which auto-pauses after 5 idle minutes. The per-activity-run orchestration charge applies on top; its exact unit price is not verified here. Measured spend is tracked in `docs/cost_report.md`.

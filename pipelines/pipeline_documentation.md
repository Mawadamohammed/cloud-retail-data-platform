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
- Next layers: `02-processed/` (Silver), `03-curated/` (Gold), `04-quarantine/`, `05-audit/`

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

The 9 files were downloaded from Kaggle and uploaded to `01-raw/<group>/` by Member 4, without modification. Member 2 verifies the upload with the validation script (section 6) and records the result in the ingestion log.

## 6. Validation script

**File:** `pipelines/ingestion/validate_ingestion.py`

For each of the 9 files the script reads the file, counts the rows, compares the count with the expected value, and writes a JSON log.

**Run locally** (on the original CSV files):

    python pipelines\ingestion\validate_ingestion.py --mode local --path <folder with the CSV files> --batch-date <YYYY-MM-DD>

**Run against Bronze on Azure:**

    pip install azure-storage-blob azure-identity
    $env:AZURE_SAS = "<token, shared privately>"     # or sign in with: az login
    python pipelines\ingestion\validate_ingestion.py --mode cloud --batch-date <YYYY-MM-DD>

The script exits with code 1 if any file is not `SUCCESS`.

**Statuses**

| Status | Meaning |
|---|---|
| SUCCESS | Row count equals the expected count |
| MISMATCH | Row count differs from the expected count |
| FAILED | The file could not be read (missing file, permissions, connection) |

## 7. Ingestion log

Each run writes `pipelines/ingestion/ingestion_log_<run_id>.json`, with one record per file:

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
| 20261129T143000Z | local (new script) | 9 | 9 SUCCESS |
| [run id] | cloud (`01-raw/`) | 9 | [ ] |

The local run confirms that the original files match the profiling numbers. The cloud run confirms that the files in Bronze match the original files. Evidence: the log files in `pipelines/ingestion/`.

## 9. Deviations from the original plan

| Plan | Actual | Reason / status |
|---|---|---|
| Ingestion Pipeline: Synapse Copy Data activity | Python validation script | The Synapse Spark quota is zero, per Member 3's update. A Copy Data pipeline does not use a Spark pool, so building it is still possible. Open: access to the workspace and agreement with Member 3 and Member 1. |
| Upload by Member 2 | Upload by Member 4 | Agreed in the team. Member 2 verifies the upload. |
| Ingestion metadata in `05-audit/ingestion/` | Log files in `pipelines/ingestion/` | The log is not yet written to the storage account. Planned once the audit folder permissions are agreed. |

## 10. Known limitations

- The script verifies row counts only. It does not compare file contents or checksums.
- Re-running the script is safe: it only reads data and writes a new log file, and never modifies Bronze.
- `order_reviews` contains multi-line comments. The script reads it with pandas, which handles them correctly. When reading it in Spark, use `multiLine=True`.

## 11. Open items

- [ ] Run the script in `cloud` mode after the upload and add the result to section 8.
- [ ] Agree the `batch_date` value with Member 4.
- [ ] Decide whether a Copy Data pipeline is built (JSON in `pipelines/ingestion/`, same logging fields) or the script stays as the ingestion check.
- [ ] Write the log to `05-audit/ingestion/` once permissions are agreed.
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
- `02_bronze_to_silver.ipynb` (v1.7): Bronze to Silver. Applies the contract renames (`product_name_lenght` to `product_name_length`, `product_description_lenght` to `product_description_length`), typing, deduplication and rule-based rejection with reason codes. Clean records go to `02-processed/<group>/<entity>/batch_date=<batch>`, rejects to `04-quarantine` with a `rejection_reason` column.
- `03_data_quality.ipynb` (v1.7): runs the data-quality checks defined in the contract (uniqueness, referential integrity with documented sentinel exclusions, value ranges, reconciliation against the profiling baseline) and writes PASS/FAIL/WARN results to `05-audit/data_quality`. The notebook stops on any FAIL.

Silver conventions (`docs/data/silver_data_contract_en.md`, v1.5):

- Grain of the fact tables is the order item. Dim_Customer is keyed on `customer_unique_id`. The stores dimension comes from sellers.
- IDs are never case-changed. Silver tables are partitioned by `batch_date`.
- 775 orders without items are kept in Silver `orders` (Gold excludes them).
- A missing product category becomes `unknown` (610 products at source).
- `geolocation` and `order_reviews` are pending team agreement, gated behind `ALLOW_PENDING`, and are not processed until decided.

Latest full run (2026-11-29, batch `2026-01-01`): all 7 active entities processed end to end, rejected = 0 everywhere, all data-quality checks PASS, one WARN (9 zero-value payments in `order_payments`). Run evidence with screenshots: `docs/run_results/README.md`.

## Design choices

Each choice below is tied to a guarantee in the Silver data contract (`docs/data/silver_data_contract_en.md`, section 11) or to an implementation detail in the notebooks.

| Decision | Why | Alternative considered |
|----------|-----|------------------------|
| **Grain is the order item** | An order has several items, so one row per item is the most detailed grain the data supports and keeps products and sellers per row. Silver `orders` stays at order level; the 775 orders with no items are kept there and excluded later in Gold. | One row per order would lose product and seller detail. |
| **Rejected rows go to quarantine, not deletion** | Every Bronze row must end in exactly one place, Silver or Quarantine (`Input = Valid + Rejected`). Each rejected row keeps its original values and a `rejection_reason` code, so a data owner can investigate and fix the source. | Dropping bad rows would hide data problems and break reconciliation. |
| **Duplicates are rejected after invalid rows are removed** | Deduplication runs on valid rows only, ordered by `_row_id`, so a bad row can never push out a good one. The first occurrence is kept; later ones are quarantined as `DUPLICATE_BUSINESS_KEY`. | Silent `dropDuplicates` would remove rows with no trace. |
| **Idempotent writes with a `batch_date` partition** | Re-running a batch overwrites only that partition (`partitionOverwriteMode = dynamic`), so repeated runs never duplicate data. Consumers filter on one `batch_date`, so batches are never mixed. The partition column has no leading underscore because Spark hides such directories. | Append-only writes would duplicate rows on every re-run. |
| **Pending entities behind `ALLOW_PENDING`** | `geolocation` and `order_reviews` are not agreed by the team yet. The notebooks stop with an error if either is selected while the flag is `False`, so nothing undecided reaches Silver by accident. | Processing everything by default would lock in unreviewed rules. |
| **Contract-driven rules in one place** | Names, types, required columns, defaults and renames are defined once per entity in the notebook rules and in the contract, so a rule change is a single, reviewable edit. | Rules scattered across code are hard to audit. |
| **Quality gates stop the run on FAIL** | `FAIL` means a contract rule is broken and the run stops at the end of notebook 03. `WARN` (for example, 9 zero-value payments) is reported without rejecting rows, so judgement calls stay visible to the team. | Logging only would let failures pass unnoticed. |
| **Managed Identity, no keys or SAS tokens** | The Synapse workspace identity holds Storage Blob Data Contributor on the lake, so no secret exists in notebooks or in this repository (guarantee G9). | Account keys or SAS tokens would have to be stored and rotated. |
| **Bronze is read-only** | No notebook writes to `01-raw`, so the raw files stay the source of truth and any batch can be re-run (guarantee G1). | Cleaning in place would destroy the original data. |
| **Separate audit zone** | Ingestion validation, profiling, reconciliation and quality results are written to `05-audit` per entity and batch, which gives a record of every run. | Console output alone is lost when the session ends. |


## How to run

Prerequisites (all in the Azure portal, resource group `rg-retail-data-platform`):

1. Storage account `stretaildatalake01` (ADLS Gen2, hierarchical namespace on) with container `retail-data`.
2. Synapse workspace `synapse-retail-mwd` and Spark pool `sparkretail` (Small, auto-pause after 5 minutes).
3. Role assignment: the workspace managed identity of `synapse-retail-mwd` holds Storage Blob Data Contributor on the storage account. The notebooks use no keys or SAS tokens.
4. The 9 Olist CSV files uploaded to `01-raw/<group>/`: `sales/` (orders, order_items, order_payments), `products/` (products, product_category_translation), `customers/`, `stores/` (sellers) and `pending/` (geolocation, order_reviews). Source: Kaggle, Olist Brazilian E-Commerce.
5. The notebooks from `notebooks/` imported into Synapse Studio and attached to `sparkretail`.

Parameters cell (first code cell of every notebook, the only place to edit):

| Parameter | Meaning | Current value |
|-----------|---------|---------------|
| `ENTITY` | Entity to process (notebooks 01, 02, 03). One entity per run. | `orders`, `order_items`, `order_payments`, `customers`, `products`, `sellers`, `product_category_translation` |
| `BATCH_DATE` | Batch identifier, used for the `batch_date=` partitions (all notebooks) | `2026-01-01` |
| `TS_FMT` | Timestamp format of the source files (notebooks 01, 02, 03) | `yyyy-MM-dd HH:mm:ss` |
| `ALLOW_PENDING` | Must stay `False` unless the team agrees on `geolocation` and `order_reviews`; the notebooks stop with an error if a pending entity is selected while it is `False` | `False` |
| `ABFSS_ACCOUNT`, `ABFSS_CONTAINER` | Storage account and container (all notebooks) | `stretaildatalake01`, `retail-data` |

Run order. Notebooks 01 to 03 run once per entity: set `ENTITY`, run 01, then 02, then 03, and repeat for the next entity. Run 03 only after 02 has finished for the same entity.

| Step | Notebook | Reads | Writes |
|------|----------|-------|--------|
| 0 | `00_validate_ingestion.ipynb` | all 9 CSV files in `01-raw` | PASS/FAIL table, `05-audit/data_quality/ingestion_validation/batch_date=<batch>` |
| 1 | `01_data_profiling.ipynb` | `01-raw` | `05-audit/data_quality/profiling/entity=<entity>/batch_date=<batch>` |
| 2 | `02_bronze_to_silver.ipynb` | `01-raw` | Silver: `02-processed/<group>/<entity>/batch_date=<batch>` (Parquet); rejects: `04-quarantine/<group>/<entity>/batch_date=<batch>`; reconciliation: `05-audit/data_quality/reconciliation/entity=<entity>/batch_date=<batch>` |
| 3 | `03_data_quality.ipynb` | Silver, quarantine, reconciliation | `05-audit/data_quality/results/entity=<entity>/batch_date=<batch>` |

Notebook 01 Part 2 is the original local pandas profiling. It fails on Synapse at its local-path cell by design, after Part 1 has finished; run it locally only to regenerate the profiling reports.

Expected outputs per entity:

- Notebook 02 prints a reconciliation with `input = valid + rejected`. For the current batch, `rejected` is 0 for all 7 active entities (see `docs/run_results/README.md`).
- Notebook 03 prints one line per check, PASS, WARN or FAIL. A FAIL breaks a contract rule and the notebook stops at the end; a WARN is an observation that does not reject rows (for example, the 9 zero-value payments).

How to read the zones:

- `04-quarantine`: rejected rows, with a `rejection_reason` column. Several reasons for one row are joined with `;` (for example, `DUPLICATE_BUSINESS_KEY` for repeated business keys). An entity with no rejected rows has no Parquet files here, which is normal.
- `05-audit`: one Parquet folder per notebook output under `data_quality/` (`ingestion_validation`, `profiling`, `reconciliation`, `results`), partitioned by `batch_date`. These are the run evidence.
- `02-processed`: read it with a filter on one `batch_date` so batches are never mixed.

Cost: Spark bills per vCore-hour while the pool is running. After a session, stop the notebook session in Synapse Studio (the pool also auto-pauses after 5 idle minutes) and check Cost Management > Cost analysis. The budget alert only notifies.

## Ingestion validation

`pipelines/ingestion/validate_ingestion.py` verifies that the 9 CSV files arrived in `01-raw` complete: per-file row counts against `data/README.md`, with statuses SUCCESS, MISMATCH or FAILED, and a JSON log per run (`pipelines/ingestion/ingestion_log_*.json`). It runs locally against the original CSVs or in cloud mode against ADLS Gen2 (SAS token from an environment variable, or an Azure login with Storage Blob Data Reader; never a token in code). Details: `pipelines/pipeline_documentation.md`.

## Security and cost

- No secrets in this repository: no SAS tokens, account keys or connection strings. Cloud access runs through the Synapse managed identity; the local validation script reads credentials from environment variables.
- Full security overview, verified Azure settings and recommended hardening: `docs/security.md`.
- Budget alert `retail-budget` (20 USD/month) is configured on the subscription. An alert notifies but does not cap spend, so Cost Management should be checked while Spark work runs.
- The Spark pool auto-pauses after 5 idle minutes to limit vCore-hour billing.

## Status

Bronze and Silver are complete and validated. Gold dimensional modeling is next.

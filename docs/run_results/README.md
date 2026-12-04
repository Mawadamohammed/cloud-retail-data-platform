# Run Results

Evidence of successful runs on Azure Synapse (Spark pool `sparkretail`).

Scope: entity `orders`, batch date `2026-01-01`.

## 00 - Validate Ingestion

Run scope: entity `orders`, batch date `2026-01-01`.

Result: 37 checks passed, 0 warnings, 0 failures. All 9 of 9 expected files are present, and the row counts match the contract.

| Screenshot | What it shows |
|---|---|
| `00_validation_session.png` | Notebook notes and parameters |
| `00_validation_checks.png` | PASS table, job execution succeeded |
| `00_validation_summary.png` | Ingestion Validation Report with 37 PASS and the row count table |

## 01 - Data Profiling

Run scope: entity `orders`, batch date `2026-01-01`.

Result: 99,441 rows and 8 columns profiled. All referential integrity checks returned 0 violations. Orders without items: 775, which matches the data contract. The profiling output is saved to the Audit layer.

| Screenshot | What it shows |
|---|---|
| `01_orders_session.png` | Parameters and Spark session start |
| `01_orders_schema_sample.png` | Row and column count, schema and sample rows |
| `01_orders_integrity_checks.png` | Referential integrity checks and the saved profile |

![00 validation summary](00_validation_summary.png)
![01 integrity checks](01_orders_integrity_checks.png)

## 02 - Bronze to Silver

| File | What it shows |
|------|---------------|
| `02_orders_session.png` | Spark session started and the notebook parameters |
| `02_orders_reconciliation.png` | Row counts: input = 99,441, valid = 99,441, rejected = 0 |
| `02_orders_rejections.png` | Rejection reason distribution (empty, because no rows were rejected) |

## 03 - Data Quality

| File | What it shows |
|------|---------------|
| `03_orders_session.png` | Spark session started and the notebook parameters |
| `03_orders_quality_report.png` | Data Quality Report: all checks PASS (schema, nulls, unique key, foreign key, rejected % under threshold) |

## 02 and 03 - All Active Entities (summary)

Run scope: all 7 active entities, batch date `2026-01-01`, Spark pool `sparkretail` on Azure Synapse. The detailed screenshots above and below cover `orders`; this table summarizes the full run.

Reconciliation rule (contract section 11): input rows = valid rows + rejected rows. No row is dropped silently.

| Entity | Input rows | Valid rows (Silver) | Rejected rows (Quarantine) | Data quality verdict |
|--------|-----------:|--------------------:|---------------------------:|----------------------|
| orders | 99,441 | 99,441 | 0 | PASS |
| order_items | 112,650 | 112,650 | 0 | PASS |
| order_payments | 103,886 | 103,886 | 0 | PASS with 1 WARN |
| customers | 99,441 | 99,441 | 0 | PASS |
| products | 32,951 | 32,951 | 0 | PASS |
| sellers | 3,095 | 3,095 | 0 | PASS |
| product_category_translation | 71 | 71 | 0 | PASS |
| **Total** | **451,535** | **451,535** | **0** | **All PASS, 1 WARN** |

Input counts match the ingestion validation log `pipelines/ingestion/ingestion_log_20261129T130437Z.json` (expected rows = actual rows for every file).

### Warning

- `order_payments`: 9 rows have `payment_value = 0`. This is a WARN, not a FAIL: the contract allows zero as a non-negative value, so the rows are kept in Silver and reported for review.

### Pending entities

`geolocation` (1,000,163 rows) and `order_reviews` (99,224 rows) passed ingestion validation but are not processed into Silver. They are out of scope and gated behind `ALLOW_PENDING`.

## 04 - Silver to Gold

Run scope: batch date `2026-01-01`, production build on 2026-11-30. Gold is written to `03-curated/` by `notebooks/04_silver_to_gold.ipynb`.

Result: `fact_sales` has 112,108 rows, and 0 rows point to an Unknown dimension key (product, customer, store and date keys all 0).

| Screenshot | What it shows |
|---|---|
| `04_gold_build.png` | Notebook 04, Fact_Sales build cell: the four Unknown-key checks all 0 and `fact_sales rows: 112108` (run of 2026-11-30) |

## 05 - Gold Reconciliation

Run scope: batch date `2026-01-01`, `notebooks/05_gold_reconciliation_tests.ipynb` against the production Gold.

Result: every check PASS. `fact_sales` row count matches the Silver `order_items` of non-canceled orders (112,108), and revenue (13,496,408.43) and freight (2,241,259.09) match Silver to the cent.

| Screenshot | What it shows |
|---|---|
| `05_gold_reconciliation.png` | Notebook 05 summary: all checks PASS and "ALL CHECKS PASSED - Gold layer reconciles with Silver." (run of 2026-11-30) |

## Serverless SQL

Run scope: Check 1 (Core KPIs) from `powerbi/tests/test_sql_results.md`, run on 2026-12-04 on the Built-in serverless SQL pool, database `retail_dw`, view `bi.vw_fact_sales`.

Result matches Gold: revenue 13,496,408.43, freight 2,241,259.09, orders 98,205, average order value 137.43, items sold 112,108.

| Screenshot | What it shows |
|---|---|
| `sql_serverless_result.png` | Check 1 result row on the Built-in serverless pool, database `retail_dw`: "Query executed successfully" (2026-12-04) |

## Pipeline run (pl_retail_end_to_end)

Run ID `04a10cef-fd6e-4d24-8866-43ac9b012da1`, 2026-12-04, triggered by hand. All 7 activities Succeeded: notebooks 00 and 02 to 07.

| Screenshot | What it shows |
|---|---|
| `pipeline_run_monitor.png` | Monitor view of run `04a10cef-fd6e-4d24-8866-43ac9b012da1` (2026-12-04): all 7 activities Succeeded (00, 02 to 07) |
| `pipeline_canvas.png` | Designer canvas of `pl_retail_end_to_end`: the 7 Notebook activities (00, 02 to 07) linked On-success |

## 08 - Delta Lake demo

Run scope: `notebooks/08_delta_lake_demo.ipynb`, run on 2026-12-04 on `sparkretail` (Spark 3.5, Delta Lake 3.2 built in). The notebook reads Gold `03-curated/fact_sales`, writes a Delta copy to `06-tmp/delta_demo/fact_sales`, runs `OPTIMIZE ... ZORDER BY (date_key)` and prints `DESCRIBE HISTORY`. Production Gold is read only; see ADR 0009.

Result: the Delta copy has 112,108 rows and the counts match the source. `OPTIMIZE` compacted the 4 data files into 1 active file of 6,779,876 bytes; the history shows version 0 `WRITE` (112,108 rows) and version 1 `OPTIMIZE` (4 files removed, 1 added). The counts come from the Delta log; files removed by `OPTIMIZE` stay on disk until `VACUUM`.

| Screenshot | What it shows |
|---|---|
| `08_delta_optimize.png` | Section 3 output: "Active data files before OPTIMIZE: 4" and "Active data files after OPTIMIZE: 1" (run of 2026-12-04) |
| `08_delta_history.png` | Section 4 output: `DESCRIBE HISTORY` with version 1 `OPTIMIZE` (numRemovedFiles 4, numAddedFiles 1) and version 0 `WRITE` (112,108 rows) |

## 09 - Dedicated SQL pool warehouse load

Run scope: `sql/07_dedicated_pool_load.sql`, run on 2026-12-04 in Synapse Studio on the dedicated SQL pool `sqlpoolretail` (DW100c, Poland Central), database `retail_dw`. The script creates the external tables over the Gold Parquet in `03-curated` and copies the 5 tables into warehouse storage with CTAS. See ADR 0010.

Result: warehouse row counts equal the lake on all 5 tables (`fact_sales` 112,108; `dim_date` 775; `dim_product` 32,952; `dim_customer` 96,097; `dim_store` 3,096). Revenue (13,496,408.43) and freight (2,241,259.09) match Gold, the Unknown-key check returns 0, and all four foreign-key joins return 112,108 rows. The pool was paused in the same sitting, after one billed clock hour of DW100c.

| Screenshot | What it shows |
|---|---|
| `sqlpool_validation.png` | Validation output in the dedicated pool: the four foreign-key join counts, the 5 row counts, and the revenue and freight totals with the 0 Unknown-key check (2026-12-04) |
| `sqlpool_paused.png` | SQL pools page of the workspace: `sqlpoolretail` status Paused (2026-12-04) |

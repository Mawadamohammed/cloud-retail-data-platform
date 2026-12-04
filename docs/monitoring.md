# Pipeline Monitoring and Health Check

Scope: how to see whether the latest batch is healthy, using the results the notebooks already save in the audit zone. The health check is `notebooks/07_pipeline_health.ipynb`. It is read-only: it reads `05-audit/data_quality/` and writes nothing.

Batch: `batch_date = 2026-01-01`. Active entities: `orders`, `order_items`, `order_payments`, `customers`, `products`, `sellers`, `product_category_translation`. `geolocation` and `order_reviews` are out of scope and are not processed.

## 1. What is checked, and where the result lives

| Step | Notebook | What it checks | Audit path (under `05-audit/data_quality/`) |
|---|---|---|---|
| Ingestion | `00_validate_ingestion.ipynb` | All 9 files present and not empty, row counts, header names | `ingestion_validation/batch_date=<batch>` |
| Profiling | `01_data_profiling.ipynb` | Nulls, duplicates, cross-table orphans, per entity (information, no pass or fail) | `profiling/entity=<entity>/batch_date=<batch>` |
| Reconciliation | `02_bronze_to_silver.ipynb` | `input rows = valid rows + rejected rows`; stops the notebook if not equal | `reconciliation/entity=<entity>/batch_date=<batch>` |
| Data quality | `03_data_quality.ipynb` | Schema, nulls, unique keys, domain rules, foreign keys, rejection rate | `results/entity=<entity>/batch_date=<batch>` |
| Gold | `05_gold_reconciliation_tests.ipynb` | Key uniqueness, grain, foreign keys, reconciliation with Silver | Printed in the notebook (nothing is saved) |

Statuses used by the checks: PASS, WARN (reported, does not stop the run) and FAIL (breaks a contract rule and stops the run: notebooks 00 and 03 end with an assert on any FAIL).

Rejection threshold: at most 5 percent of input rows rejected per entity (`THRESHOLD_PCT = 5.0` in notebook 03). The Silver data contract records this threshold as kept at 5 percent (decision 4 in section 15).

## 2. Health check notebook

`07_pipeline_health.ipynb` reads the audit results of one batch and prints:

1. One row per entity: status, input, valid and rejected rows, whether the counts reconcile, and the number of PASS, WARN and FAIL checks.
2. Every WARN and FAIL check with its details.
3. The ingestion validation summary.
4. A verdict: `HEALTHY` or `ATTENTION NEEDED`.

Entity status:

| Status | Meaning |
|---|---|
| PASS | All checks PASS and `input = valid + rejected` |
| WARN | No FAIL, at least one WARN |
| FAIL | At least one FAIL check, or the counts do not reconcile |
| NOT RUN | No reconciliation or no quality results found for the batch |

Set `RAISE_ON_FAIL = True` in the configuration cell to make the notebook stop with an error when any entity is FAIL or NOT RUN, or when the ingestion validation has a FAIL.

## 3. Run order

1. `00_validate_ingestion` (all 9 files).
2. `01_data_profiling`, `02_bronze_to_silver`, `03_data_quality`, one entity per run, for each active entity.
3. `04_silver_to_gold`, then `05_gold_reconciliation_tests`.
4. `06_business_insights` for the read-only queries over Gold.
5. `07_pipeline_health` to see the state of the whole batch.

The Synapse pipeline `pl_retail_end_to_end` runs notebooks 00 and 02 to 07 in this order (section 8); notebook 01 stays manual.

## 4. What to do when a status is not PASS

| Status | Action |
|---|---|
| NOT RUN | Run notebooks 02 and 03 for that entity and batch, then run the health check again. |
| FAIL from ingestion validation | Check the upload in `01-raw` (missing file, wrong file, changed header) before running any other notebook. |
| FAIL because counts do not reconcile | Re-run notebook 02 for the entity. Writes only replace the `batch_date` partition, so a re-run does not duplicate data. |
| FAIL from a quality check | Read the check name and details in section 2 of the health check, fix the cause in Bronze or in the rules, re-run notebooks 02 and 03 for the entity. |
| WARN | Read the details. A WARN does not stop the pipeline; document the decision if the rows are kept. |

Known WARN in the latest full run: 9 rows in `order_payments` have `payment_value = 0`. The contract allows zero as a non-negative value, so the rows stay in Silver (`docs/run_results/README.md`).

## 5. Limits

- The health check shows the state saved by the last run of each notebook. It does not re-run any check and does not look at the data itself.
- Notebook 05 saves nothing, so Gold results are not part of the health check. The Gold run result is in `docs/dimensional_model_documentation.md` (section 7).
- There is no scheduled run and no alert on a failure. The notebooks can be run by hand, or through the Synapse pipeline `pl_retail_end_to_end` (section 8), which is triggered by hand.

## 6. Cost

One short Spark session on the existing `sparkretail` pool (Small, auto-pause after 5 idle minutes): about fifteen small Parquet reads and no write. The cost comes from the session time. Stop the session after the run. The measured cost is not recorded here yet; see `docs/cost_report.md` for how to read it.


## 7. Latest health check

Run of `notebooks/07_pipeline_health.ipynb` on Synapse on 2026-11-30 for batch `2026-01-01`. All cells ran without errors. The audit results it read were last saved on 2026-11-29 (last checked column).

| Entity | Status | Input rows | Valid rows | Rejected rows | Reconciles | WARN checks |
|---|---|---:|---:|---:|---|---:|
| orders | PASS | 99,441 | 99,441 | 0 | true | 0 |
| order_items | PASS | 112,650 | 112,650 | 0 | true | 0 |
| order_payments | WARN | 103,886 | 103,886 | 0 | true | 1 |
| customers | PASS | 99,441 | 99,441 | 0 | true | 0 |
| products | PASS | 32,951 | 32,951 | 0 | true | 0 |
| sellers | PASS | 3,095 | 3,095 | 0 | true | 0 |
| product_category_translation | PASS | 71 | 71 | 0 | true | 0 |
| Total | | 451,535 | 451,535 | 0 | | 1 |

The counts match the run results in `docs/run_results/README.md`. The WARN on `order_payments` is consistent with the known warning there: 9 rows have `payment_value = 0`, which the contract allows (see section 4 of this page).

## 8. Synapse pipeline

The notebooks can also be run as one pipeline: `pl_retail_end_to_end` in the Synapse workspace runs notebooks 00, then 02 to 07, in order with On-success links. It is started by hand (Trigger now); there is no schedule. A failed activity stops the chain and marks the run Failed. Runs are watched in the Monitor hub under Pipeline runs.

Notebook 01 stays out of the pipeline on purpose: its second part is local pandas code that is marked "Not for running on Synapse", and a pipeline runs the whole notebook. Its profiling output for this batch already exists in `05-audit` from the manual full run, so the health check is unaffected.

First run: 2026-12-04, all 7 activities Succeeded, about 14.5 minutes end to end. Full details and settings: `pipelines/pipeline_documentation.md`, section 12.


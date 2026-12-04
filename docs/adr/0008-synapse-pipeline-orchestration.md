# ADR 0008: Synapse pipeline for end-to-end orchestration

Date: 2026-12-04
Status: Implemented

## Context

Running the notebooks by hand means starting eight notebooks in the right order and waiting between them. That is error-prone and slow to repeat, and it makes a full re-run hard to demonstrate. The project brief asks for monitored pipeline execution.

## Decision

One Synapse pipeline, `pl_retail_end_to_end` in workspace `synapse-retail-mwd`, runs the stages in order with On-success links: `00_validate_ingestion`, `02_bronze_to_silver`, `03_data_quality`, `04_silver_to_gold`, `05_gold_reconciliation_tests`, `06_business_insights`, `07_pipeline_health`. It is triggered by hand; there is no schedule. A failed activity stops the chain and marks the run Failed.

Notebook 01 stays out of the pipeline on purpose: its Part 2 is local pandas code, marked "Not for running on Synapse", and a pipeline runs the whole notebook. Its profiling output for this batch already exists in `05-audit` from the manual full run, so the health check is unaffected.

Notebooks 02 and 03 are the only activities with a parameters cell (`ENTITY = orders`, `BATCH_DATE = 2026-01-01`); the other notebooks use their built-in defaults, which point at the same batch.

## Consequences

- A full run is one click and about 14.5 minutes. First successful run: 2026-12-04, run `04a10cef`, all 7 activities Succeeded.
- No schedule means no surprise runs and no recurring cost: the pipeline object costs nothing, and a run only pays for Spark session time on `sparkretail`, which auto-pauses after 5 idle minutes (ADR 0006).
- Re-running is safe: writes replace only the `batch_date` partition, and Gold is overwritten with deterministic keys (ADR 0003).
- Runs are watched in the Monitor hub under Pipeline runs; notebook 07 prints the per-entity health view at the end.

## Evidence

- `pipelines/pipeline_documentation.md`, section 12 (activities, parameters, Spark settings, run history).
- `docs/monitoring.md`, section 8.
- `docs/run_results/pipeline_run_monitor.png`: Monitor view of run `04a10cef`, all 7 activities Succeeded.

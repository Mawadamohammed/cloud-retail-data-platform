# ADR 0009: Delta Lake and Z-ordering shown on a copy, production Gold stays Parquet

Date: 2026-12-04
Status: Implemented

## Context

The project brief lists Delta Lake and Z-ordering as optional extras. The Gold layer is plain Parquet in `03-curated/`, and the Built-in serverless SQL pool and Power BI already read it. Converting production Gold to Delta would touch every downstream reader for no measured need: at 112,108 rows, `fact_sales` is small.

## Decision

Show Delta Lake and Z-ordering once, on a copy. `notebooks/08_delta_lake_demo.ipynb` reads Gold `fact_sales`, writes it in Delta format to the scratch path `06-tmp/delta_demo/fact_sales`, runs `OPTIMIZE ... ZORDER BY (date_key)` and prints `DESCRIBE HISTORY`. Production Gold stays Parquet (ADR 0003). Delta Lake 3.2 is built into the Synapse Spark 3.5 runtime on `sparkretail`, so no package or configuration setup is needed.

## Consequences

- The demo ran on 2026-12-04: the Delta copy has 112,108 rows and the row counts match the source. `OPTIMIZE` compacted the 4 data files into 1 active file of 6,779,876 bytes. `DESCRIBE HISTORY` shows version 0 `WRITE` and version 1 `OPTIMIZE`, which is what makes time travel (`VERSION AS OF`) possible.
- The notebook counts active files from the Delta log, not the folder. Files that `OPTIMIZE` removes stay on disk until `VACUUM`, so a plain folder listing shows more files than the table uses. An earlier version of the demo counted the folder and printed 5 files after `OPTIMIZE` (the 4 removed files plus the 1 active one), which read as if compaction had failed; the count now comes from the log.
- No production impact: the demo writes only under `06-tmp/`, reads `03-curated/` read-only, and the demo folder can be deleted from the storage container at any time.
- Honest limitation: at this data size Z-ordering brings no measurable speed-up. The point is to show the feature working end to end, not to improve this project's performance.
- Cost: one short Spark session on `sparkretail`, which auto-pauses after 5 idle minutes (ADR 0006); see `docs/cost_report.md`.

## Evidence

- `notebooks/08_delta_lake_demo.ipynb`, run outputs saved on 2026-12-04.
- `docs/run_results/08_delta_optimize.png` and `docs/run_results/08_delta_history.png`.
- `docs/run_results/README.md`, section "08 - Delta Lake demo".

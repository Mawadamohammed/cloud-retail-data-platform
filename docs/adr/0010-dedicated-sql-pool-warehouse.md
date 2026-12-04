# ADR 0010: Physical warehouse load on a small dedicated SQL pool, kept paused

Date: 2026-12-04
Status: Implemented

## Context

The project brief asks to "load curated data into a warehouse". The serving layer so far is the serverless SQL database `retail_dw`: external tables and `bi` views over the Gold Parquet in `03-curated/`. That answers "query the lake", but no data is physically loaded into warehouse storage, which a strict reading of the brief can require. A dedicated SQL pool bills by the clock hour (DW100c: 1.51 USD/hour in Poland Central, Azure Retail Prices API, checked 2026-12-04), and partial hours round up, so a permanently running pool does not fit the student budget (20 USD/month alert, December headroom about 9 USD).

## Decision

Load the 5 Gold tables physically into a dedicated SQL pool `sqlpoolretail` at the smallest size, DW100c, in one sitting, then pause the pool in the same sitting. `sql/07_dedicated_pool_load.sql` first creates a database master key (a dedicated pool requires one before any database scoped credential; serverless does not), then reads `03-curated/` through external tables using the workspace Managed Identity (no keys, ADR 0002) and copies the tables with CTAS into real warehouse tables: dimensions REPLICATEd, `fact_sales` ROUND_ROBIN (no skew concern at 112,108 rows), all with clustered columnstore indexes. The dedicated pool parser is stricter than serverless: it rejects `DROP ... IF EXISTS` on every object kind, so the script guards drops with catalog views (`sys.external_tables`, `sys.database_scoped_credentials`, `sys.external_data_sources`, `sys.external_file_formats`) and `OBJECT_ID` for the physical tables. The pool stays paused; it is resumed only when the physical warehouse must be shown, and deleted when the project ends. The serverless `retail_dw` stays the always-available, zero-idle-cost query layer for Power BI.
- Two Parquet reading quirks, found during the 2026-12-04 run and baked into the script: the pool matches Parquet fields by ordinal position, not by name, so `ext.fact_sales` is declared in the true file order (verified with `sp_describe_first_result_set` over the files: `date_key, store_key, customer_key, product_key, sales_key, ...`), while the warehouse table keeps the documented column order through the named CTAS select; and a Parquet DATE is stored as int32 days since 1970-01-01, which the pool cannot read into a DATE column, so `ext.dim_date.[date]` is INT and the CTAS converts it back with `DATEADD`. A wrong assumption here fails loudly on type mismatches but silently on same-type column swaps, which is why the script validates with foreign-key join counts (all four must be 112,108), not only row counts and totals.
- Validation on the load run: lake rows = warehouse rows on all 5 tables (fact_sales 112,108; dim_date 775; dim_product 32,952; dim_customer 96,097; dim_store 3,096), revenue 13,496,408.43 and freight 2,241,259.09 match Gold, 0 Unknown-key rows, all four FK joins 112,108.

## Consequences

- "Load curated data into a warehouse" is now literally true: the fact table and all four dimensions sit physically in warehouse storage, with row-count and totals validation printed by the script.
- Cost of the load sitting: 1 clock hour of DW100c, 1.51 USD (pool created 18:08 EET and paused 18:37 EET, so only the 18:00-19:00 clock hour bills; the 2026-12-05 cost reading confirms the final number). While paused, only storage bills: about 7 MB of data plus 7 days of incremental backups, well under 0.05 USD for the month.
- The pause discipline is what makes this affordable: an unpaused DW100c costs about 36 USD/day. Pause is a step in the runbook, and the `retail-budget` alerts at 10, 16 and 20 USD are the backstop.
- The warehouse is a snapshot: re-running Gold means re-running `sql/07_dedicated_pool_load.sql`, which is idempotent (drop plus CTAS).

## Evidence

- `sql/07_dedicated_pool_load.sql` and its validation output, run 2026-12-04.
- `sqlpool_validation.png` and `sqlpool_paused.png` in `docs/run_results/` (validation output and pool status Paused).
- `docs/cost_report.md`, section 1 (December reading).
- Azure Retail Prices API: DW100c, region polandcentral, 1.51 USD/hour, checked 2026-12-04.

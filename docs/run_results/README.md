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

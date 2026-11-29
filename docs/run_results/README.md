# Run Results

Evidence of successful runs on Azure Synapse (Spark pool `sparkretail`).

Scope: entity `orders`, batch date `2026-01-01`.

## 02_bronze_to_silver

| File | What it shows |
|------|---------------|
| `02_orders_session.png` | Spark session started and the notebook parameters |
| `02_orders_reconciliation.png` | Row counts: input = 99,441, valid = 99,441, rejected = 0 |
| `02_orders_rejections.png` | Rejection reason distribution (empty, because no rows were rejected) |

## 03_data_quality

| File | What it shows |
|------|---------------|
| `03_orders_session.png` | Spark session started and the notebook parameters |
| `03_orders_quality_report.png` | Data Quality Report: all checks PASS (schema, nulls, unique key, foreign key, rejected % under threshold) |

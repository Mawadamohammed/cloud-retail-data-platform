# Run Results

Evidence of a successful run of the `02_bronze_to_silver` notebook on Azure Synapse (Spark pool `sparkretail`).

Scope: entity `orders`, batch date `2026-01-01`.

| File | What it shows |
|------|---------------|
| `02_orders_session.png` | Spark session started and the notebook parameters |
| `02_orders_reconciliation.png` | Row counts: input = 99,441, valid = 99,441, rejected = 0 |
| `02_orders_rejections.png` | Rejection reason distribution (empty, because no rows were rejected) |

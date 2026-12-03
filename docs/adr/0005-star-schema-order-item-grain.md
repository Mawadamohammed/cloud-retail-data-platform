# ADR 0005: Star schema at order-item grain

Date: 2026-11-30
Status: Implemented (documents current behaviour). Decisions 1 to 6 of the Gold documentation, dated 2026-12-03, describe what the Gold notebook does today.

## Context

Analytics (Power BI) needs a model that is simple to query and keeps product and seller detail. An Olist order has several items, from several sellers.

## Decision

Gold is a star schema in `03-curated`:

- Fact table `Fact_Sales`: one row per order item (`order_id` + `order_item_id`).
- Dimensions: `Dim_Date`, `Dim_Product`, `Dim_Customer` (keyed on `customer_unique_id`), `Dim_Store` (built from `sellers`, because the dataset has no physical stores).
- Surrogate keys are a deterministic `xxhash64` of the natural key, so a re-run produces identical keys.
- Every dimension has one Unknown member with key `-1`. A fact row whose dimension match is missing points to it; orphan rows are not rejected.
- Dimensions are SCD Type 1 (overwrite). `net_sales` equals item price (no discount field in the data); freight is a separate measure. Canceled orders are excluded from the fact.

## Consequences

- Product and seller detail is kept per row; one row per order would lose it.
- Total sales are not changed by missing keys. Current data has 0 rows pointing to an Unknown member.
- Orders with no items (775) stay in Silver `orders` and never enter the fact.
- No change history for dimensions; upgrading to Type 2 later does not change the fact.
- Open point: the Silver contract (section 15, decision 1) still lists the orphan policy as open, while the Gold documentation and notebooks implement the Unknown member. The two documents should be reconciled.

## Evidence

- `docs/dimensional_model_documentation.md`; `docs/star_schema_diagram.png`.
- `notebooks/04_silver_to_gold.ipynb` (build, `fact_sales` 112,108 rows, 0 rows to an Unknown key) and `notebooks/05_gold_reconciliation_tests.ipynb` (all checks passed: keys unique, grain, foreign keys, row count and revenue equal to Silver).

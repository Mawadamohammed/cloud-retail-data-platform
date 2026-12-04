# Data Lineage

Scope: how data moves from the Olist CSV files (Bronze) to Silver and Gold in the Cloud Retail Data Platform, which notebook produces each layer, where it is stored, and which keys link the tables.

Storage: ADLS Gen2 account `stretaildatalake01`, container `retail-data`, accessed through the Synapse workspace Managed Identity. Silver batch consumed by the Gold build: `batch_date = 2026-01-01`.

## 1. Flow overview

```mermaid
flowchart LR
    CSV["9 Olist CSV files"] --> RAW["Bronze: 01-raw"]
    RAW --> N00["00 validate ingestion"]
    RAW --> N01["01 data profiling"]
    RAW --> N02["02 bronze to silver"]
    N02 --> SILVER["Silver: 02-processed"]
    N02 --> QUAR["Quarantine: 04-quarantine"]
    SILVER --> N03["03 data quality"]
    QUAR --> N03
    SILVER --> N04["04 silver to gold"]
    N04 --> GOLD["Gold: 03-curated"]
    GOLD --> N05["05 gold reconciliation"]
    SILVER --> N05
    N00 --> AUDIT["Audit: 05-audit"]
    N01 --> AUDIT
    N02 --> AUDIT
    N03 --> AUDIT
    GOLD --> N06["06 business insights"]
    AUDIT --> N07["07 pipeline health"]
```

Notebooks 05, 06 and 07 only read (05 reads Gold and Silver, 06 reads Gold, 07 reads Audit). They write nothing to storage; 05 fails if a check fails. The Synapse pipeline `pl_retail_end_to_end` runs notebooks 00 and 02 to 07 in order, triggered by hand (notebook 01 stays manual; see `docs/monitoring.md`).

## 2. Layers and zones

| Layer | Zone path | Format | Produced by | Notes |
|---|---|---|---|---|
| Bronze | `01-raw/<group>/<file>.csv` | CSV, as uploaded | Ingestion (upload) | Never modified by the notebooks. Checked by notebook 00. |
| Silver | `02-processed/<group>/<entity>/` | Parquet, partitioned by `batch_date` | Notebook 02 | Valid, typed, deduplicated rows. Adds `batch_date` and `_is_manual_addition`; keeps `_source_file` and `_processed_at` for traceability. |
| Quarantine | `04-quarantine/<group>/<entity>/` | Parquet, partitioned by `batch_date` | Notebook 02 | Rejected rows with original values (`_orig_*`), `rejection_reason` and `rejected_at`. |
| Gold | `03-curated/<table>/` | Parquet | Notebook 04 | Star schema: `fact_sales`, `dim_product`, `dim_customer`, `dim_store`, `dim_date`. |
| Audit | `05-audit/data_quality/...` | Parquet | Notebooks 00 to 03 | See section 5. |

The first Gold run used the isolated path `06-tmp/gold_smoke_test/`. The production run wrote to `03-curated/` on 2026-11-30.

## 3. Notebooks

| Notebook | Reads | Writes |
|---|---|---|
| `00_validate_ingestion.ipynb` | Bronze, all 9 files | Audit: `ingestion_validation` |
| `01_data_profiling.ipynb` (Part 1, Synapse) | Bronze, one entity per run | Audit: `profiling` |
| `02_bronze_to_silver.ipynb` | Bronze, one entity per run | Silver, Quarantine, Audit: `reconciliation` |
| `03_data_quality.ipynb` | Silver, Quarantine, Audit reconciliation | Audit: `results` |
| `04_silver_to_gold.ipynb` | Silver, 6 entities (section 4), one `batch_date` | Gold, 5 tables |
| `05_gold_reconciliation_tests.ipynb` | Gold and Silver | Nothing (pass or fail checks) |
| `06_business_insights.ipynb` | Gold, 5 tables | Nothing (read-only insights, results in `docs/insights.md`) |
| `07_pipeline_health.ipynb` | Audit: results of notebooks 00, 02 and 03 | Nothing (read-only health view) |

## 4. Per-entity flow, Bronze to Silver

Groups and file names are the `FILES` mapping in `02_bronze_to_silver.ipynb`. Business keys are the `keys` rules in the same notebook.

| Entity | Bronze file | Group | Business key | Used by Gold |
|---|---|---|---|---|
| `orders` | `olist_orders_dataset.csv` | `sales` | `order_id` | Fact_Sales, Dim_Date, Dim_Customer |
| `order_items` | `olist_order_items_dataset.csv` | `sales` | `order_id`, `order_item_id` | Fact_Sales |
| `order_payments` | `olist_order_payments_dataset.csv` | `sales` | `order_id`, `payment_sequential` | Not used |
| `customers` | `olist_customers_dataset.csv` | `customers` | `customer_id` | Dim_Customer, Fact_Sales |
| `products` | `olist_products_dataset.csv` | `products` | `product_id` | Dim_Product |
| `product_category_translation` | `product_category_name_translation.csv` | `products` | `product_category_name` | Dim_Product |
| `sellers` | `olist_sellers_dataset.csv` | `stores` | `seller_id` | Dim_Store |
| `geolocation` | `olist_geolocation_dataset.csv` | `pending` | none (full-row duplicates) | Not processed |
| `order_reviews` | `olist_order_reviews_dataset.csv` | `pending` | `review_id`, `order_id` | Not processed |

Paths for an entity, with `<group>` and `<entity>` from the table:

- Bronze: `01-raw/<group>/<file>`
- Silver: `02-processed/<group>/<entity>/batch_date=<batch>/`
- Quarantine: `04-quarantine/<group>/<entity>/batch_date=<batch>/`

Example for `orders`: `01-raw/sales/olist_orders_dataset.csv` to `02-processed/sales/orders/batch_date=2026-01-01/`.

Row counts of the run on batch `2026-01-01` (`docs/run_results/README.md`):

| Entity | Input rows | Silver rows | Quarantine rows |
|---|---:|---:|---:|
| orders | 99,441 | 99,441 | 0 |
| order_items | 112,650 | 112,650 | 0 |
| order_payments | 103,886 | 103,886 | 0 |
| customers | 99,441 | 99,441 | 0 |
| products | 32,951 | 32,951 | 0 |
| sellers | 3,095 | 3,095 | 0 |
| product_category_translation | 71 | 71 | 0 |
| Total | 451,535 | 451,535 | 0 |

Rule: input rows = valid rows + rejected rows, checked at the end of notebook 02. `geolocation` and `order_reviews` are out of scope and are gated by `ALLOW_PENDING`, so they have no Silver or Quarantine output.

## 5. Audit outputs

All under `05-audit/data_quality/`:

| Path | Written by |
|---|---|
| `ingestion_validation/batch_date=<batch>` | Notebook 00 |
| `profiling/entity=<entity>/batch_date=<batch>` | Notebook 01 |
| `reconciliation/entity=<entity>/batch_date=<batch>` | Notebook 02 |
| `results/entity=<entity>/batch_date=<batch>` | Notebook 03 |

## 6. Silver to Gold

```mermaid
flowchart LR
    ORD["orders"] --> FS["fact_sales"]
    ITM["order_items"] --> FS
    CUS["customers"] --> FS
    CUS --> DC["dim_customer"]
    ORD --> DC
    ORD --> DD["dim_date"]
    PRD["products"] --> DP["dim_product"]
    TRN["product_category_translation"] --> DP
    SEL["sellers"] --> DS["dim_store"]
    DP -.-> FS
    DC -.-> FS
    DS -.-> FS
    DD -.-> FS
```

Solid arrows are data sources. Dotted arrows are foreign keys from `fact_sales` to a dimension.

| Gold table | Built from (Silver) | Primary key | Notes |
|---|---|---|---|
| `fact_sales` | `order_items` joined to `orders` (on `order_id`) and to `customers` (on `customer_id`) | `sales_key` = xxhash64(`order_id`, `order_item_id`) | One row per order item. Canceled orders are excluded. |
| `dim_product` | `products` left joined to `product_category_translation` (on `product_category_name`) | `product_key` = xxhash64(`product_id`) | `category` is the English name, with the Portuguese name as fallback. |
| `dim_customer` | `customers`, with `orders` to find the latest purchase | `customer_key` = xxhash64(`customer_unique_id`) | One row per `customer_unique_id`. If it has several geographies, the row from the most recent order is kept. |
| `dim_store` | `sellers` | `store_key` = xxhash64(`seller_id`) | A store is a seller. |
| `dim_date` | `orders` (min and max `order_purchase_timestamp`) | `date_key` = yyyymmdd as integer | One row per calendar day in the range. |

Foreign keys in `fact_sales`:

| Column | Points to | Computed from |
|---|---|---|
| `date_key` | `dim_date.date_key` | `order_purchase_timestamp` of the order, as a date, yyyymmdd |
| `product_key` | `dim_product.product_key` | xxhash64(`product_id`) |
| `customer_key` | `dim_customer.customer_key` | xxhash64(`customer_unique_id`), found through `orders.customer_id` and `customers.customer_id` |
| `store_key` | `dim_store.store_key` | xxhash64(`seller_id`) |

Every dimension has one Unknown member with key `-1`. A fact row with no match in a dimension is mapped to `-1` and kept. In the production run, 0 fact rows point to an Unknown key.

## 7. Gold run result

Observed on 2026-11-30 (`docs/dimensional_model_documentation.md`, section 7):

- `fact_sales`: 112,108 rows, 0 rows with an Unknown dimension key.
- Notebook 05: all checks passed. `sum(sales_amount)` = 13,496,408.43 and `sum(freight_value)` = 2,241,259.09, both matching Silver.

## 8. Limits and open points

- Silver `order_payments` is not used by Gold.
- `geolocation` and `order_reviews` are not processed beyond Bronze.
- Re-runs are idempotent. Silver and Quarantine overwrite only the `batch_date` partition; Gold tables are overwritten with deterministic keys. Readers must filter on one `batch_date` so batches are not mixed (Silver contract section 11.2).
- The orphan-key policy is closed (Silver data contract, section 15, decision 1, closed 2026-12-03): a broken foreign key is kept in Silver and reported, and Gold maps it to the Unknown member (key -1), which is what notebook 04 implements.
- The consumption layer (serverless SQL and Power BI) is described in `docs/dimensional_model_documentation.md` and is not part of this lineage.

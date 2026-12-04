# Data Contract

## 1. Naming
- All columns: lowercase snake_case.
- Renames in Silver: `product_name_lenght` → `product_name_length`, `product_description_lenght` → `product_description_length`.

## 2. Data types (Silver)
| Type | Columns |
|---|---|
| string | all IDs, status, city, state, payment_type, category names |
| string (5 chars) | all `*_zip_code_prefix` |
| timestamp | all `*_timestamp`, `*_date`, `*_at` columns in orders; `shipping_limit_date` |
| decimal(10,2) | price, freight_value, payment_value |
| int | order_item_id, payment_sequential, payment_installments, product_* counts and measures |

## 3. Keys
customers: customer_id | orders: order_id | order_items: (order_id, order_item_id) | products: product_id | sellers: seller_id | order_payments: (order_id, payment_sequential)

## 4. Decisions
- Store dimension = Sellers (assumption; not real branch data).
- Fact grain: one row per order item (order_id + order_item_id).
- Dim_Customer is built on customer_unique_id.
- Orders without items (775, non-completed statuses) are excluded from Fact_Sales.
- Missing product_category_name → `unknown`.
- Missing translations added manually: pc_gamer → pc_gamer, portateis_cozinha_e_preparadores_de_alimentos → portable_kitchen_food_preparers.
- Net Sales = item price. `freight_value` is a separate column (see section 7, item 1).

## 5. Bronze
Raw files are kept unchanged, with original names and types.

## 6. Bronze location (actual)

Storage account: `stretaildatalake01` (ADLS Gen2), container: `retail-data`.
Path pattern: `abfss://retail-data@stretaildatalake01.dfs.core.windows.net/01-raw/<group>/<file>.csv`

Raw files are kept unchanged, with their original names.

| Group folder | Files |
|---|---|
| `01-raw/sales/` | olist_orders_dataset.csv, olist_order_items_dataset.csv, olist_order_payments_dataset.csv |
| `01-raw/products/` | olist_products_dataset.csv, product_category_name_translation.csv |
| `01-raw/customers/` | olist_customers_dataset.csv |
| `01-raw/stores/` | olist_sellers_dataset.csv |
| `01-raw/pending/` | olist_order_reviews_dataset.csv, olist_geolocation_dataset.csv (out of scope) |

Other layers in the same container:

| Layer | Path |
|---|---|
| Silver | `02-processed/<group>/<entity>/` |
| Gold | `03-curated/<table>/` |
| Quarantine | `04-quarantine/<group>/<entity>/` |
| Audit | `05-audit/` |

Access: Synapse uses its Managed Identity. No SAS tokens or keys in code or on GitHub.
The Silver layer rules are in `docs/data/silver_data_contract_en.md`. If anything conflicts, this document is the reference for names, types and decisions.

## 7. Decisions

All items below were closed on 2026-12-03 by recording what the current code does. No code was changed.

| # | Decision | Owner | Status |
|---|---|---|---|
| 1 | Net Sales definition: does it include `freight_value`? | Member 5 | Closed: Gold `net_sales` is the item price. `freight_value` is a separate column (`notebooks/04_silver_to_gold.ipynb`). |
| 2 | Are `order_reviews` and `geolocation` in project scope? | Member 1 | Closed: out of scope. They are not processed (`ALLOW_PENDING = False` in `notebooks/02_bronze_to_silver.ipynb`) and are not used in the Star Schema. |
| 3 | Missing product weight/dimensions (2 rows): quarantine or default value? | Member 4 | Closed: the rows are kept with NULL. Only `product_id` is required in Silver; the descriptive product columns may be NULL. |
| 4 | `payment_type = not_defined` (3 rows): keep or flag? | Member 4 | Closed: kept as a normal value. No rule rejects or flags it (the column is only lowercased). |
| 5 | Synapse / ADLS Gen2 availability (affects paths and orchestration) | Member 1, Member 3 | Closed: both are in use. Storage account `stretaildatalake01` (container `retail-data`), Synapse workspace `synapse-retail-mwd`, serverless SQL database `retail_dw`. |
| 6 | Category `unknown` (610 products) has no row in the translation table | Member 4, Member 5 | Closed: left join in Gold. These products keep the category `unknown` (no manual row is added for it); `bi.vw_dim_product` shows it as `Unknown`. |

## 8. Null handling (agreed defaults)
- Delivery/approval dates in `orders`: keep NULL (not an error).
- `product_category_name` NULL → `unknown`.
- A record is quarantined (with a reason) if `order_id`, `product_id`, `seller_id` or `customer_id` is NULL. A record whose parent does not exist is not quarantined in Silver; the foreign key check in notebook 03 reports it, and Gold maps it to the Unknown member (decision 1 in section 15 of the Silver data contract).

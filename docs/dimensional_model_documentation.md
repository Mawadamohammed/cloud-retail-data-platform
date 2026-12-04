# Dimensional Model Documentation
**Retail Data Platform - DEPI Graduation Project**
**Role: Member 5 - Data Modeling & Gold Engineer**
**Dataset: Olist Brazilian E-Commerce**

---

## 1. Design decisions (closed as implemented, 2026-12-03)

These decisions describe what `notebooks/04_silver_to_gold.ipynb` does today.

| # | Decision | Reason |
|---|----------|--------|
| 1 | **Dim_Store is built from Olist `sellers`** | Olist is a marketplace dataset with no physical stores. A seller is the closest concept to a store. The Power BI "Store Analysis" pages therefore read as seller analysis. |
| 2 | **Net Sales = item price** | Olist has no discount field. Freight is kept as a separate measure. If the team defines Net Sales differently (e.g. price + freight), only the `net_sales` expression in the build notebook changes. |
| 3 | **Canceled orders are excluded from the fact** | They carry no completed revenue. Team can relax this filter if they want a full order funnel. |
| 4 | **Grain = one row per order item** | The most detailed grain Olist supports; quantity is always 1 per row. |
| 5 | **Orphan foreign keys map to an Unknown member, never rejected** | Implemented in `notebooks/04_silver_to_gold.ipynb`. Keeps total sales unchanged. Current data has 0 orphans (Data Quality FK orphans = 0); this protects against future data changes. |
| 6 | **SCD Type 1 (overwrite) for all dimensions** | Olist is a static historical extract; no change tracking is required. The model can be upgraded to Type 2 later without changing the fact. |

## 2. Star schema overview

- **Fact table:** `Fact_Sales`
- **Dimensions:** `Dim_Date`, `Dim_Product`, `Dim_Customer`, `Dim_Store`
- **Surrogate keys:** deterministic `xxhash64` hash of the natural key. Re-running the same batch reproduces identical keys, so reloads are idempotent and never create duplicates.

- **Unknown member:** every dimension has one fixed row with surrogate key `-1` (`Dim_Product`: product_id `UNKNOWN`, category `Unknown`; `Dim_Customer` (customer_unique_id) and `Dim_Store` (seller_id): natural key `UNKNOWN`; `Dim_Date`: null date, labels `Unknown`). A fact row whose FK has no match in its dimension is assigned `-1`, so the fact keeps every row and sales sums equal Silver. Power BI shows these rows as `Unknown`.

See `star_schema_diagram.png` for the visual.

## 3. Fact_Sales

**Grain:** one row per order item (`order_id` + `order_item_id`).

| Column | Type | Description |
|--------|------|-------------|
| sales_key | bigint (PK) | Surrogate key: xxhash64(order_id, order_item_id) |
| date_key | int (FK) | To Dim_Date. The **order purchase date**: `order_purchase_timestamp` of the parent order, cast to a date, format yyyymmdd. Not the approval, shipping or delivery date. Dim_Date is generated from the min/max of this same column |
| product_key | bigint (FK) | To Dim_Product |
| customer_key | bigint (FK) | To Dim_Customer: xxhash64(customer_unique_id) of the order's customer |
| store_key | bigint (FK) | To Dim_Store (seller) |
| order_id | string | Degenerate dimension: natural order id |
| order_item_id | int | Item sequence within the order |
| quantity | int | Always 1 (Olist sells one unit per order item) |
| sales_amount | decimal(12,2) | Item price |
| freight_value | decimal(12,2) | Shipping charged on the item |
| net_sales | decimal(12,2) | = price (see decision 2) |
| order_status | string | Delivered, shipped, etc. (canceled excluded) |

## 4. Dimensions

### Dim_Date (generated)
Generated from the min/max of `order_purchase_timestamp`. One row per calendar day.

| Column | Type | Description |
|--------|------|-------------|
| date_key | int (PK) | yyyymmdd |
| date | date | Calendar date |
| year, quarter, month, day | int | Date parts |
| month_name, weekday | string | Labels for Power BI axes |

### Dim_Product (SCD Type 1)

| Column | Type | Description |
|--------|------|-------------|
| product_key | bigint (PK) | xxhash64(product_id) |
| product_id | string | Natural key |
| category | string | English category name (from translation table, falls back to Portuguese) |
| product_weight_g, product_length_cm, product_height_cm, product_width_cm | numeric | Physical attributes |

### Dim_Customer (SCD Type 1)

One row per real customer (`customer_unique_id`), as the Silver contract defines it. `customer_id` is the per-order id in Olist, so it is **not** kept in the dimension: keying on it would repeat the same person in several rows. `Fact_Sales` resolves it while loading (`orders.customer_id` joined to `customers.customer_id` to get `customer_unique_id`, then hashed). If a customer_unique_id appears with more than one geography, the row from the customer's most recent order is kept (ties broken by `customer_id`), so the key stays unique and the result is deterministic.


| Column | Type | Description |
|--------|------|-------------|
| customer_key | bigint (PK) | xxhash64(customer_unique_id) |
| customer_unique_id | string | Natural key: stable id of the real person across orders (per the Silver Data Contract v1.5) |
| customer_city, customer_state, customer_zip_code_prefix | string | Geography for regional analysis |

### Dim_Store (SCD Type 1, from sellers - decision 1)

| Column | Type | Description |
|--------|------|-------------|
| store_key | bigint (PK) | xxhash64(seller_id) |
| seller_id | string | Natural key |
| store_city, store_state, store_zip_code_prefix | string | Seller geography, renamed to store_* for the model |

## 5. Data quality & reconciliation rules

Implemented in `05_gold_reconciliation_tests.ipynb` (fails loudly on any violation):

1. **PK uniqueness** on all five Gold tables, plus `customer_unique_id` unique in Dim_Customer and its row count equal to the distinct `customer_unique_id` count in Silver.
2. **Grain check:** no duplicate (order_id, order_item_id) in Fact_Sales.
3. **Referential integrity:** zero orphan FKs (fact anti-join each dimension = 0 rows). Each dimension must contain exactly one Unknown row (`-1`). The notebook also **reports** how many fact rows point to Unknown per key (expected 0). This count is informational and does not fail the run.
4. **Row-count reconciliation:** Fact_Sales rows = Silver order_items joined to non-canceled orders.
   - Worked on the 2026-01-01 batch: Silver order_items has 112,650 rows, of which 542 belong to the 461 canceled orders, leaving 112,108 in Fact_Sales. At order level, 99,441 Silver orders minus 775 orders with no items minus those 461 canceled orders leaves 98,205 distinct orders in the fact. The only filter is order_status != 'canceled' and no row is rejected.
5. **Revenue reconciliation:** sum(sales_amount) matches Silver within 0.01.
6. **Freight reconciliation:** sum(freight_value) matches Silver within 0.01.
7. **Null checks:** no null keys or measures in the fact.

## 6. Build & storage layout

- Build: `04_silver_to_gold.ipynb` (PySpark, Synapse Spark pool; overwrite mode, idempotent).
- Storage account / container (per Silver Data Contract v1.5): `stretaildatalake01` / `retail-data` on ADLS Gen2.
- Silver batch consumed by both notebooks: `batch_date = 2026-01-01` (confirmed from the audit and reports).
- Silver inputs. Entity path is `02-processed/<group>/<entity>/` (Silver Data Contract v1.6 section on zones, and `silver_path()` in `02_bronze_to_silver.ipynb`). The notebook writes Parquet with `partitionBy("batch_date")`, so the physical folder is e.g. `02-processed/sales/orders/batch_date=2026-01-01/`. The `<group>` level is part of the path; a path without it (`02-processed/<entity>/batch_date=<batch>`) does not match the code. Paths used here:
  `02-processed/sales/orders`, `02-processed/sales/order_items`, `02-processed/products/products`,
  `02-processed/products/product_category_translation`, `02-processed/customers/customers`,
  `02-processed/stores/sellers`. Every Silver read filters on one `batch_date` so batches never mix.
- Gold output: Parquet in `03-curated/` (the first run used the isolated smoke-test path `06-tmp/gold_smoke_test/`; the production run wrote to `03-curated/`):
  `fact_sales/`, `dim_product/`, `dim_customer/`, `dim_store/`, `dim_date/`
- Consumption: Synapse serverless SQL external tables / views over `03-curated/`, then Power BI Import mode (Member 6).
- The 775 orders without items never enter Fact_Sales: the grain starts from `order_items`, so the inner join drops them (Silver contract decision 8 in section 15, satisfied by construction).

## 7. Run status

Built and verified on Synapse (Spark pool `sparkretail`) from the Silver batch `2026-01-01`, then published to `03-curated/` on 2026-11-30. Observed results: `fact_sales` has 112,108 rows and 0 rows point to an Unknown dimension key. `05_gold_reconciliation_tests.ipynb` passed all checks: the Fact row count equals the Silver `order_items` count of non-canceled orders (112,108; Silver has 112,650 items in total), and `sum(sales_amount)` (13,496,408.43) and `sum(freight_value)` (2,241,259.09) match Silver.

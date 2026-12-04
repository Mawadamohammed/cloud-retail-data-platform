# Silver Data Contract: Bronze to Silver

| Field | Value |
|---|---|
| Document ID | `docs/data/silver_data_contract_en.md` |
| Version | 1.6 |
| Date | 2026-12-03 |
| Owner | Member 4 (PySpark & Data Quality), Mawada |
| Implemented by | `notebooks/02_bronze_to_silver.ipynb`, `notebooks/03_data_quality.ipynb` |
| Validated by | `notebooks/01_data_profiling.ipynb` |
| Consumers | Member 5 (Gold / Star Schema), Member 6 (BI and reporting) |
| Upstream documents | `docs/data/data_contract.md`, `docs/data/data_dictionary.md`, `docs/data/source_schema.md`, `docs/data/data_profiling_report.md` |
| Status | Decisions in section 15 closed as implemented on 2026-12-03 |
| Language | English edition |

---

## 0. Purpose and relationship to the upstream contract

This document is the contract for the transformation layer. It states exactly what comes out of Bronze, how it is converted, what gets rejected and why, and what the code guarantees.

**Relationship to `data_contract.md`:** this document complements the upstream contract. It does not replace it.

| Topic | Authoritative document |
|---|---|
| Column names, types, keys and decisions (Store = Sellers, grain, Dim_Customer, the 775 exclusion, `unknown`) | `docs/data/data_contract.md` (upstream) |
| Meaning of each column | `docs/data/data_dictionary.md` |
| Source types as they appear in the CSV files | `docs/data/source_schema.md` |
| **The transformation itself: steps, rejection rules, quarantine, guarantees, audit** | **This document** |

If the two documents disagree on a column name, a type or a decision, the upstream contract (`data_contract.md`) is the reference, and the disagreement is a bug in this document that must be fixed. Any change here must be made together with the matching change upstream (section 16).

**Summary in six lines:**

1. Silver holds the Bronze rows after the contracted names and types are applied, minus the rejected rows.
2. Every Bronze row ends in exactly one place: Silver or Quarantine. No row is lost and no row is duplicated.
3. Every rejection carries a reason code (`rejection_reason`) and keeps the original values next to it.
4. Re-running the same batch (`batch_date`) does not duplicate data.
5. Bronze is read-only: the code never writes to it or modifies it.
6. Any `FAIL` quality check stops the run. Nothing passes silently.

---

## 1. Scope

### 1.1 In scope

| Entity | Source file | Status |
|---|---|---|
| `orders` | `olist_orders_dataset.csv` | Active |
| `order_items` | `olist_order_items_dataset.csv` | Active |
| `order_payments` | `olist_order_payments_dataset.csv` | Active |
| `customers` | `olist_customers_dataset.csv` | Active |
| `products` | `olist_products_dataset.csv` | Active |
| `sellers` | `olist_sellers_dataset.csv` | Active |
| `product_category_translation` | `product_category_name_translation.csv` | Active |
| `order_reviews` | `olist_order_reviews_dataset.csv` | **Out of scope** (decision 2 in section 15), blocked in code |
| `geolocation` | `olist_geolocation_dataset.csv` | **Out of scope** (decision 2 in section 15), blocked in code |

The code refuses to run these entities unless `ALLOW_PENDING = True`. The flag stays `False`: the two files are out of scope and the Star Schema does not use them.

### 1.2 Out of scope

- **Gold layer:** Fact_Sales, Dim_* tables, Net Sales, the Store = Sellers decision, excluding the 775 orders from the fact table. Owner: Member 5.
- **Ingestion:** downloading the CSV files, uploading them to `01-raw`, and recording the ingestion batch. Owner: Member 2.
- **BI and dashboards.** Owner: Member 6.
- **Any business logic**, such as revenue calculations or customer segmentation. Silver keeps the source facts as they are after cleaning. It does not add business meaning.

---

## 2. Layer locations and storage contract

Primary setup: **ADLS Gen2** on the Azure for Students subscription, accessed through the Synapse workspace Managed Identity. No SAS token and no keys in the code.

Base: `abfss://retail-data@stretaildatalake01.dfs.core.windows.net/`

| Layer | Path | Format | Owner | Write mode |
|---|---|---|---|---|
| Raw (Bronze) | `01-raw/<group>/<file>.csv` | CSV | Member 2 | **Read-only from this layer** |
| Processed (Silver) | `02-processed/<group>/<entity>/` | Parquet | Member 4 | Partition overwrite (`batch_date`) |
| Quarantine | `04-quarantine/<group>/<entity>/` | Parquet | Member 4 | Partition overwrite (`batch_date`) |
| Audit | `05-audit/data_quality/{profiling,reconciliation,results}/entity=<entity>/batch_date=<batch>/` | Parquet | Member 4 | Overwrite per entity and batch |

`<group>` is `sales` (orders, order_items, order_payments), `products` (products, product_category_translation), `customers`, `stores` (sellers), or `pending` (order_reviews, geolocation).

**Rule:** a change to the storage account name is made in the Parameters cell only (`ABFSS_ACCOUNT`) and touches no other code.

---

## 3. Batch identity and run order

| Item | Rule |
|---|---|
| Batch key | `batch_date` as `YYYY-MM-DD`, set in the Parameters cell |
| Source of truth for the batch | The same batch recorded in Member 2's `pipelines/ingestion/ingestion_log_*.json` |
| Unit of run | One entity per run (`ENTITY` parameter) |
| Run order | `01_data_profiling` (optional but recommended), then `02_bronze_to_silver` for each entity, then `03_data_quality` for each entity |
| Dependency order | Reference tables first: `customers`, `products`, `sellers`, `product_category_translation`, then `orders`, then `order_items` and `order_payments`, so the FK checks find their reference tables ready |
| Failure behaviour | Any failed `assert` means the run failed, and the batch is not declared complete |

---

## 4. Naming rules

| Rule | Implementation | Example |
|---|---|---|
| Lowercase snake_case column names | Strip symbols, split camelCase, lowercase | `Order Purchase Timestamp` becomes `order_purchase_timestamp` |
| Rename misspelled source columns | Explicit rename table | `product_name_lenght` becomes `product_name_length` |
| IDs keep their original case | Trim only | `customer_id` is left as it is |
| Empty text `""` means NULL | Trim, then `""` becomes NULL | `" "` becomes NULL |
| Status columns are lowercased | `order_status`, `payment_type` | `DELIVERED` becomes `delivered` |
| City name case | **Not normalised** (decision 5 in section 15) | `sao paulo` and `São Paulo` stay as they are |

**Complete rename table:**

| Source column | Silver column | Reason |
|---|---|---|
| `product_name_lenght` | `product_name_length` | Misspelling in the source |
| `product_description_lenght` | `product_description_length` | Misspelling in the source |

> Renaming a column after this point breaks the joins that Members 5 and 6 build on. Any addition must be documented here first and announced to the team.

---

## 5. Data types

| Contract type | Spark type | Cast rule | Notes |
|---|---|---|---|
| `string` | `string` | Trim, then `""` becomes NULL | All IDs, statuses and names |
| `string (5)` (zip) | `string` | Must match `^[0-9]{1,5}$`, then left-pad with zeros to 5 characters | A value that does not match becomes NULL, which raises `INVALID_TYPE_<col>` |
| `timestamp` | `timestamp` | `to_timestamp(col, TS_FMT)` | `TS_FMT = "yyyy-MM-dd HH:mm:ss"` |
| `decimal(10,2)` | `decimal(10,2)` | Direct cast | Maximum value 99,999,999.99 |
| `int` | `int` | Cast to double, then to int | So values such as `"29.0"` do not fail |
| `double` | `double` | Direct cast | Geolocation coordinates only |

**Timestamp format:** the format `yyyy-MM-dd HH:mm:ss` is defined once in `TS_FMT` and applied to every timestamp column. It was read from `source_schema.md` and **still needs confirmation on the first real run**. If it is wrong, every row of that table lands in Quarantine with `INVALID_TYPE_<col>`. The profiling cell detects this before the run through `unparseable purchase ts`.

**Cast rule:** the original value is copied to `_orig_<col>` before the cast. If the original is not NULL and the cast result is NULL, the row is rejected with `INVALID_TYPE_<col>`. If the original is NULL, the row is not rejected; section 8 decides based on whether the column is required.

---

## 6. Silver schema (columns, types, nullability, rules)

`NN` means the column cannot be NULL in Silver. `-` means NULL is allowed. These types are checked literally in `03_data_quality` (check `schema: <col>`). Every NN column is enforced: either it is in the required list in section 8, where a NULL is rejected as `MISSING_REQUIRED_<col>`, or it is protected by a default (`product_category_name`).

### 6.1 `orders` (8 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `order_id` | string | NN | PK. Order identifier |
| `customer_id` | string | NN | FK to `customers.customer_id`. The customer key for this order, which changes per order |
| `order_status` | string | NN | Lowercase. Allowed values in 10.1 |
| `order_purchase_timestamp` | timestamp | NN | When the order was placed |
| `order_approved_at` | timestamp | - | Payment approval time. NULL is normal on incomplete orders |
| `order_delivered_carrier_date` | timestamp | - | Handed to the carrier |
| `order_delivered_customer_date` | timestamp | - | Delivered to the customer |
| `order_estimated_delivery_date` | timestamp | NN | Estimated delivery date |

### 6.2 `order_items` (7 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `order_id` | string | NN | PK with `order_item_id`, FK to `orders` |
| `order_item_id` | int | NN | PK. Item sequence within the order |
| `product_id` | string | NN | FK to `products` |
| `seller_id` | string | NN | FK to `sellers` |
| `shipping_limit_date` | timestamp | NN | The seller's shipping deadline |
| `price` | decimal(10,2) | NN | Item price. Greater than or equal to 0 |
| `freight_value` | decimal(10,2) | NN | Freight cost for the item. Greater than or equal to 0 |

### 6.3 `order_payments` (5 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `order_id` | string | NN | PK with `payment_sequential`, FK to `orders` |
| `payment_sequential` | int | NN | PK. Payment sequence within the order |
| `payment_type` | string | NN | Lowercase. Allowed values in 10.2 |
| `payment_installments` | int | NN | Number of installments. Greater than or equal to 0 |
| `payment_value` | decimal(10,2) | NN | Payment amount. Greater than or equal to 0 |

### 6.4 `customers` (5 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `customer_id` | string | NN | PK. One key per order |
| `customer_unique_id` | string | NN | The real customer (basis of Dim_Customer in Member 5's work) |
| `customer_zip_code_prefix` | string (5) | NN | 5 characters with leading zeros |
| `customer_city` | string | NN | City |
| `customer_state` | string | NN | State code |

### 6.5 `products` (9 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `product_id` | string | NN | PK |
| `product_category_name` | string | NN | FK to `product_category_name_translation`. Empty becomes `"unknown"` (default applied before validation) |
| `product_name_length` | int | - | Name length in characters. Greater than or equal to 0. Renamed from `lenght` |
| `product_description_length` | int | - | Description length. Greater than or equal to 0. Renamed from `lenght` |
| `product_photos_qty` | int | - | Number of photos. Greater than or equal to 0 |
| `product_weight_g` | int | - | Weight in grams. Greater than or equal to 0 |
| `product_length_cm` | int | - | Length in cm. Greater than or equal to 0 |
| `product_height_cm` | int | - | Height in cm. Greater than or equal to 0 |
| `product_width_cm` | int | - | Width in cm. Greater than or equal to 0 |

> The descriptive columns are allowed to be NULL by design. The source is missing the category, the name length, the description length and the photo count on 610 products, and the weight and the three dimensions on 2 products. `product_id` is the only required column here, and `product_category_name` is NOT NULL after the default is applied.

### 6.6 `sellers` (4 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `seller_id` | string | NN | PK. Represents the Store dimension |
| `seller_zip_code_prefix` | string (5) | NN | 5 characters with leading zeros |
| `seller_city` | string | NN | City |
| `seller_state` | string | NN | State code |

### 6.7 `product_category_translation` (2 columns)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `product_category_name` | string | NN | PK (Portuguese) |
| `product_category_name_english` | string | NN | English translation |

> Two manual rows are added **after** reconciliation and flagged with `_is_manual_addition = true`. Details in 9.3.

### 6.8 `order_reviews` (7 columns) (**out of scope**)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `review_id` | string | NN | Review identifier. Not unique in the source (98,410 distinct values over 99,224 rows), so it is not a key on its own; see decision 6 in section 15 |
| `order_id` | string | NN | FK to `orders` |
| `review_score` | int | NN | 1 to 5. Out of range is a WARN, not a rejection |
| `review_comment_title` | string | - | Comment title |
| `review_comment_message` | string | - | Comment text |
| `review_creation_date` | timestamp | NN | When the review was created |
| `review_answer_timestamp` | timestamp | NN | When it was answered |

**Deduplication key** (decision 6 in section 15): the code uses `(review_id, order_id)`. It only applies if the entity is enabled, and reviews are out of scope.

### 6.9 `geolocation` (5 columns) (**out of scope**)

| Column | Type | Null | Rule / description |
|---|---|---|---|
| `geolocation_zip_code_prefix` | string (5) | NN | Zip code prefix |
| `geolocation_lat` | double | NN | Latitude |
| `geolocation_lng` | double | NN | Longitude |
| `geolocation_city` | string | NN | City |
| `geolocation_state` | string | NN | State |

**There is no business key**, so deduplication runs on the full row (`DUPLICATE_ROW`).

---

## 7. System columns (metadata)

### 7.1 In Silver (added to every row)

| Column | Type | Description |
|---|---|---|
| `_source_file` | string | Full path of the source file (traceability) |
| `_processed_at` | timestamp | Run time |
| `batch_date` | string | Batch key `YYYY-MM-DD` (partition column) |
| `_is_manual_addition` | boolean | `true` only on rows added by hand (the translations) |

`_row_id` (ordering only), `_orig_*` and `_reasons` are not written to Silver.

### 7.2 In Quarantine (in addition to the normalised source columns)

| Column | Type | Description |
|---|---|---|
| `rejection_reason` | string | One reason code, or several separated by `;` |
| `rejected_at` | timestamp | Rejection time |
| `batch_date` | string | Batch key |
| `_orig_<col>` | string | The original value before casting, for every cast column |
| `_source_file` | string | Source file |
| `_processed_at` | timestamp | Run time |

---

## 8. Transformation pipeline (order of operations)

The order below is part of the contract. Changing it changes the result.

| # | Step | What happens |
|---|---|---|
| 1 | Read | Every column as `string`, no inferSchema, with `multiLine` and `escape`, adding `_source_file`, `_processed_at` and `_row_id` |
| 2 | Normalise names | snake_case, then the rename table |
| 3 | Clean text | Trim, `""` becomes NULL, lowercase the status columns |
| 4 | Defaults | Empty `product_category_name` becomes `"unknown"` |
| 5 | Cast | Per the type table, saving `_orig_<col>`. A column named in the contract but missing from the source prints a warning and is skipped; it is **not** a rejection reason |
| 6 | Validate | Collect the rejection reasons in `_reasons` |
| 7 | Deduplicate | On valid records only (section 9.2) |
| 8 | Write | Silver and Quarantine, partition overwrite on `batch_date` |
| 9 | Reconcile | Re-read from storage, `assert input = valid + rejected`, write the audit record |
| 10 | Manual additions | Translations only, after reconciliation |

**Required columns per entity** (a NULL here raises `MISSING_REQUIRED_<col>`):

| Entity | Required columns |
|---|---|
| `orders` | `order_id`, `customer_id`, `order_status`, `order_purchase_timestamp`, `order_estimated_delivery_date` |
| `order_items` | `order_id`, `order_item_id`, `product_id`, `seller_id`, `price`, `shipping_limit_date`, `freight_value` |
| `order_payments` | `order_id`, `payment_sequential`, `payment_type`, `payment_value`, `payment_installments` |
| `customers` | `customer_id`, `customer_unique_id`, `customer_zip_code_prefix`, `customer_city`, `customer_state` |
| `products` | `product_id`. `product_category_name` is guaranteed non-null by the `unknown` default, not by a required check |
| `sellers` | `seller_id`, `seller_zip_code_prefix`, `seller_city`, `seller_state` |
| `product_category_translation` | `product_category_name`, `product_category_name_english` |
| `order_reviews` | `review_id`, `order_id`, `review_score`, `review_creation_date`, `review_answer_timestamp` |
| `geolocation` | `geolocation_zip_code_prefix`, `geolocation_lat`, `geolocation_lng`, `geolocation_city`, `geolocation_state` |

---

## 9. Quality rules and rejection contract

### 9.1 Rejection reasons

| Code | Meaning | Applied when | Effect |
|---|---|---|---|
| `MISSING_REQUIRED_<col>` | A required column is empty | After trimming and defaults | Row goes to Quarantine |
| `INVALID_TYPE_<col>` | The value exists but the cast failed | Original is not NULL and the result is NULL | Row goes to Quarantine |
| `NEGATIVE_<col>` | A negative value in a column that must be 0 or more | After the cast | Row goes to Quarantine |
| `DUPLICATE_BUSINESS_KEY` | The same business key appears more than once | After invalid rows are removed | The first row is kept, the rest go to Quarantine |
| `DUPLICATE_ROW` | The whole row repeats (tables with no key) | geolocation only | The first row is kept, the rest go to Quarantine |

When a row has more than one reason, they are joined in `rejection_reason` with `;`, for example `MISSING_REQUIRED_customer_id;INVALID_TYPE_price`.

### 9.2 Deduplication rule

- Ordering inside each key: `row_number() over (partition by <key> order by _row_id)`. The first row is kept.
- `_row_id` follows the file read order (partition, then row), so the result is **deterministic** for the same file and the same number of partitions. If the file is split differently, the order can change and the surviving row of a duplicate group can differ. The counts stay correct; the identity of the kept row may not.
- Deduplication runs on **valid records only**, so a bad row cannot push out a good one.
- This means a row can be recorded as `DUPLICATE_BUSINESS_KEY` even though it is itself valid. That is intended: the first occurrence is the accepted version.

### 9.3 Manual additions (translations)

| Source category | English |
|---|---|
| `pc_gamer` | `pc_gamer` |
| `portateis_cozinha_e_preparadores_de_alimentos` | `portable_kitchen_food_preparers` |

- Added once only. If a category is already present, it is not duplicated.
- Flagged with `_is_manual_addition = true` and `_source_file = "manual"`.
- Excluded from the reconciliation counts and the uniqueness checks, and covered by a separate check.

### 9.4 Warn-only rules (never reject, always reported)

| Rule | Entity | Why warn |
|---|---|---|
| `order_approved_at >= order_purchase_timestamp` | orders | Illogical ordering, but the decision belongs to the team |
| `order_delivered_customer_date >= order_purchase_timestamp` | orders | Same reason |
| `price > 0` | order_items | A zero price can be a free item or a gift |
| `payment_value > 0` | order_payments | Zero payments exist in the source |
| `review_score` between 1 and 5 | order_reviews | Team decision |
| `unknown` category count equals 610 | products | Matches the profiling report |
| Both manual translations are present | product_category_translation | Confirms the decision was applied |
| Orders without items equals 775 | orders | The exclusion decision belongs to Member 5 |
| Rejection rate at or below 5% | every entity | Threshold kept at 5% (decision 4 in section 15) |

---

## 10. Allowed values

### 10.1 `orders.order_status` (lowercase)

`delivered` | `shipped` | `canceled` | `unavailable` | `invoiced` | `processing` | `created` | `approved`

These values are documented in `data_dictionary.md`. Any other value passes through unchanged and is not rejected, but it shows up in the `order_status` distribution in the report and should be reviewed.

### 10.2 `order_payments.payment_type` (lowercase)

`credit_card` | `boleto` | `voucher` | `debit_card` | `not_defined`

### 10.3 Sentinels

| Value | Meaning | Where |
|---|---|---|
| `unknown` | Category empty in the source | `products.product_category_name` |
| `manual` | Row added by hand, not from the CSV | `_source_file` |

---

## 11. Guarantees provided by this layer

These are the guarantees Members 5 and 6 build on. Each one has a check in `03_data_quality` or an `assert` in `02_bronze_to_silver`.

| ID | Guarantee | How it is enforced |
|---|---|---|
| G1 | **Bronze is never modified**: no write to `01-raw` | The code only reads, and nothing writes to the raw path |
| G2 | **Input = Valid + Rejected** for every entity and batch | Re-read from storage plus an `assert`. A failure means the run failed |
| G3 | **Idempotency**: re-running the same `batch_date` does not duplicate data | `partitionOverwriteMode = dynamic`, writing only to the batch partition |
| G4 | **Determinism** for a fixed input layout: same file, same partition count and same batch produce the identical result | Duplicate ordering on `_row_id`, no sampling and no randomness |
| G5 | **Schema stability**: every column in section 6 is present with the right type, and all names are lowercase snake_case | The `schema: <col>` checks plus the name check |
| G6 | **Traceability**: every rejected row has a reason code and its original values | `rejection_reason`, `_orig_*` and `_source_file` |
| G7 | **Transparency**: manual additions are flagged and excluded from the counts | `_is_manual_addition` |
| G8 | **Audit trail** for every run | The `05-audit/` artifacts (section 12) |
| G9 | **No secrets in the code** | Managed Identity. No SAS tokens or keys in the notebook or on GitHub |
| G10 | **Failures are visible**: any `FAIL` check stops the run | `assert not failed` at the end of `03` |
| G11 | **Types ready for consumption**: `decimal(10,2)` and `timestamp` can be aggregated directly | The cast in `02` and the check in `03` |

### 11.1 Non-guarantees

| Not guaranteed | Owner / where it is covered |
|---|---|
| Source completeness or freshness (the right row counts) | Member 2 (ingestion log) |
| Business correctness (Net Sales, grain, Store = Sellers) | Member 5 and `data_contract.md` |
| The orphan policy (reject or Unknown member) | Decision 1 in section 15: orphans are not rejected in Silver, the FK check reports them, and Gold maps them to the Unknown member |
| That `TS_FMT` matches the real files before the first run | Confirmed by `01_data_profiling` |
| City name cleanliness (case and abbreviations) | Not normalised (decision 5 in section 15) |
| `review_id` as a valid key | Decision 6 in section 15 (reviews are out of scope) |
| The absence of extra columns: if the CSV gains a column, it appears in Silver as text and is not rejected | Schema review on every batch |

### 11.2 How consumers read Silver (Members 5 and 6)

1. Always filter on the batch: `filter(col("batch_date") == "<batch>")`, so two batches are never mixed.
2. Exclude manual additions when counting source rows: `filter(~col("_is_manual_addition"))`.
3. Join on the keys listed in section 6. There are no surrogate keys in Silver; generating them is Gold work.
4. If you need rejected rows, for example to analyse data quality, read them from `04-quarantine` with the same `batch_date` and read `rejection_reason`.
5. Any column starting with `_` is a system column. You may filter on it, but you must not treat it as business data.

---

## 12. Audit artifacts

| Artifact | Path | Columns |
|---|---|---|
| Profiling | `05-audit/data_quality/profiling/entity=<e>/batch_date=<b>/` | `column, total_rows, null_or_empty, null_pct, distinct_values, entity, batch_date, profiled_at` |
| Reconciliation | `05-audit/data_quality/reconciliation/entity=<e>/batch_date=<b>/` | `entity, batch_date, input_count, valid_count, rejected_count, reconciled, run_at` |
| Quality results | `05-audit/data_quality/results/entity=<e>/batch_date=<b>/` | `check_name, status (PASS/FAIL/WARN), details, entity, batch_date, checked_at` |
| Report (text) | `docs/run_results/README.md` | Summary, checks table, rejection reason distribution |

---

## 13. Failure modes and first response

| Symptom | Most likely cause | First action |
|---|---|---|
| Very high rejection rate in `orders`, or every timestamp rejected | `TS_FMT` does not match the files | Run `01` and check `unparseable purchase ts` |
| `Path does not exist` | Wrong storage or container name, or the file is not in the right group folder | Check `ABFSS_ACCOUNT` and the `01-raw/<group>/` path |
| A column-missing warning for a source column | The CSV column name differs from the contract | Check `source_schema.md` and tell the team |
| `Reconciliation FAILED` | A concurrent run on the same batch, or a partial write | Re-run the same `batch_date` after confirming no other job is running |
| `schema: <col>` FAIL | A change in the cast rules or in the contract | Check section 6 and update both documents together |
| `unknown` category count is not 610 | A different or incomplete products file | Check the source row count |
| High rejection rate in `geolocation` (around 26%) | Full-row duplicates counted as rejections | Expected. See decision 3 in section 15 (the entity is out of scope and blocked in code unless enabled) |

---

## 14. How to verify compliance

1. Run `01_data_profiling` for each entity and compare the counts with `data/README.md`.
2. Run `02_bronze_to_silver` for each entity in the order given in section 3.
3. Run `03_data_quality` for each entity.
4. Expected result: every check `PASS`, `WARN` only for the rules in 9.4, and every `WARN` recorded in the report with the team's decision.
5. Keep the screenshots in `docs/run_results/`. They are supporting evidence, not a substitute for the audit numbers.

---

## 15. Decisions

| # | Decision | Options | Behavior in code | Owner | Impact if changed | Status |
|---|---|---|---|---|---|---|
| 1 | Orphan rows (broken FK) | Reject in Quarantine, or add an Unknown member | **Not rejected** in Silver. The FK check reports a FAIL. Gold maps an FK without a match to the Unknown member (key -1) | Member 1 and 5 | If rejected, Silver counts drop and `Input = Valid + Rejected` still holds | Closed 2026-12-03: Unknown member |
| 2 | Net Sales (with or without `freight_value`) | - | Gold: `net_sales` = item price; `freight_value` is a separate column | Member 5 | Gold only | Closed 2026-12-03: as implemented |
| 3 | Handling duplicate `geolocation` rows | Reject, aggregate, or ignore | The entity is out of scope and blocked in code (`ALLOW_PENDING = False`). If it is enabled, duplicates are rejected as `DUPLICATE_ROW` | Member 1 | The geolocation rejection rate | Closed 2026-12-03: not applicable while out of scope |
| 4 | Accepted rejection threshold | 5% initially | `THRESHOLD_PCT = 5.0` | Team | WARN or FAIL | Closed 2026-12-03: kept at 5% |
| 5 | City name case normalisation | Normalise, or leave as is | Not normalised | Member 1 | Dimension values in Gold | Closed 2026-12-03: left as is |
| 6 | `order_reviews` key | `review_id` (not unique in the source), or `(review_id, order_id)` | `(review_id, order_id)`, only if the entity is enabled; it is out of scope | Team | Duplicate reviews | Closed 2026-12-03: not applicable while out of scope |
| 7 | Date-order rules: WARN or reject | WARN, or reject | WARN | Team | Quarantine counts | Closed 2026-12-03: WARN |
| 8 | Excluding the 775 orders from Fact_Sales | - | Silver keeps them and the report counts them; Gold starts from `order_items`, so they are not in Fact_Sales | Member 5 | Gold only | Closed 2026-12-03: as implemented |

Each decision is recorded here with its date, and the code is updated in the same pull request. The decisions above record the behavior of the current code; no code was changed to close them.

---

## 16. Change management

1. Any change to a column name, a type, a rejection rule or a required column is a **contract change**.
2. The change goes in one pull request: the code, this document, and `data_contract.md` if the change touches a name, a type or a decision.
3. It is announced to the team before merging, especially to Members 5 and 6, who consume the layer.
4. The version number goes up and a row is added to section 17.
5. A change that alters the result of an existing batch means re-running that batch, never a manual fix in Silver.

---

## 17. Version history

| Version | Date | Change | By |
|---|---|---|---|
| 1.0 | 2026-11-28 | First release: 7 active entities and 2 pending, transformation and rejection rules, guarantees. English edition of the Arabic review copy | Member 4 |
| 1.1 | 2026-11-28 | Wording fixes: products required-columns note, and the `review_id` option line in open decision #6 | Member 4 |
| 1.2 | 2026-11-28 | Nullability tightened: the 16 columns that are never null in the source are now NOT NULL and enforced as required columns | Member 4 |
| 1.3 | 2026-11-28 | Legacy path removed: the experimental `wasbs` / `euidatapipe01` option and its SAS-from-Key-Vault note are gone. ADLS Gen2 through the Synapse Managed Identity is now the only storage path | Member 4 |
| 1.4 | 2026-11-29 | Storage account name corrected from `stretaildatalake` to `stretaildatalake01`, matching the live account. No other change | Member 4 |
| 1.5 | 2026-11-29 | Partition column renamed from `_batch_date` to `batch_date`. Spark treats directories whose names start with an underscore as hidden, so reads over the partitioned Silver and Quarantine paths found no files (UNABLE_TO_INFER_SCHEMA). No other change | Member 4 |
| 1.6 | 2026-12-03 | Decisions in section 15 closed as implemented; no code changed. Header row, language note and screenshots path corrected to match the repository | Member 4 |

---

## 18. References

- `docs/data/data_contract.md`: the upstream contract (names, types, keys, decisions)
- `docs/data/data_dictionary.md`: column descriptions
- `docs/data/source_schema.md`: source types
- `docs/data/data_profiling_report.md`: source counts and known issues
- `data/README.md`: files and row counts
- `pipelines/pipeline_documentation.md`: pipeline description
- `notebooks/02_bronze_to_silver.ipynb`, `notebooks/03_data_quality.ipynb`: reference implementation

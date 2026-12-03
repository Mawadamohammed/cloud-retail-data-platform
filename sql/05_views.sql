/* =====================================================================
   File          : sql/05_views.sql
   Purpose       : Clean views in schema [bi]: the ONLY objects Power BI should read.
                   One view per Gold table (keeps the star schema intact in Power BI).
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw (schema bi)
   Run order     : step 5 of 5 (01, 02, 03, 04, 05)
   Prerequisites : 01 to 04 have been run (the views read the ext tables).
   Re-runnable   : yes (CREATE OR ALTER VIEW)
   Notes         :
     * Column names stay snake_case (Data Contract); only derived columns are added.
     * The DB collation is BIN2 (case-sensitive), so 'unknown' (Silver) and 'Unknown'
       (Unknown member) would be two different categories, normalised in vw_dim_product.
     * Unknown member rows (key -1) are kept on purpose so fact rows never disappear.
     * Region columns = the standard 5 macro-regions of Brazil, derived from the state code.
   ===================================================================== */

/* ---------- bi.vw_dim_date ---------- */
CREATE OR ALTER VIEW bi.vw_dim_date AS
SELECT
    date_key,
    [date],
    [year],
    [quarter],
    [month],
    month_name,
    [day],
    [weekday],
    CASE WHEN date_key = -1 THEN 'Unknown'
         ELSE CONCAT([year], '-', RIGHT(CONCAT('0', [month]), 2)) END AS year_month,
    CASE WHEN date_key = -1 THEN 'Unknown'
         ELSE CONCAT([year], '-Q', [quarter]) END                     AS year_quarter
FROM ext.dim_date;
GO

/* ---------- bi.vw_dim_product ---------- */
CREATE OR ALTER VIEW bi.vw_dim_product AS
SELECT
    product_key,
    product_id,
    CASE WHEN category IS NULL OR LOWER(category) = 'unknown' THEN 'Unknown'
         ELSE category END AS category,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM ext.dim_product;
GO

/* ---------- bi.vw_dim_customer ---------- */
CREATE OR ALTER VIEW bi.vw_dim_customer AS
SELECT
    customer_key,
    customer_unique_id,
    customer_city,
    customer_state,
    customer_zip_code_prefix,
    CASE
        WHEN UPPER(customer_state) IN ('AC','AP','AM','PA','RO','RR','TO')                THEN 'North'
        WHEN UPPER(customer_state) IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')      THEN 'Northeast'
        WHEN UPPER(customer_state) IN ('DF','GO','MT','MS')                               THEN 'Central-West'
        WHEN UPPER(customer_state) IN ('ES','MG','RJ','SP')                               THEN 'Southeast'
        WHEN UPPER(customer_state) IN ('PR','RS','SC')                                    THEN 'South'
        ELSE 'Unknown'
    END AS customer_region
FROM ext.dim_customer;
GO

/* ---------- bi.vw_dim_store  (store = seller) ---------- */
CREATE OR ALTER VIEW bi.vw_dim_store AS
SELECT
    store_key,
    seller_id,
    store_city,
    store_state,
    store_zip_code_prefix,
    CASE
        WHEN UPPER(store_state) IN ('AC','AP','AM','PA','RO','RR','TO')                   THEN 'North'
        WHEN UPPER(store_state) IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')         THEN 'Northeast'
        WHEN UPPER(store_state) IN ('DF','GO','MT','MS')                                  THEN 'Central-West'
        WHEN UPPER(store_state) IN ('ES','MG','RJ','SP')                                  THEN 'Southeast'
        WHEN UPPER(store_state) IN ('PR','RS','SC')                                       THEN 'South'
        ELSE 'Unknown'
    END AS store_region
FROM ext.dim_store;
GO

/* ---------- bi.vw_fact_sales ---------- */
CREATE OR ALTER VIEW bi.vw_fact_sales AS
SELECT
    sales_key,
    date_key,
    product_key,
    customer_key,
    store_key,
    order_id,
    order_item_id,
    quantity,
    sales_amount,
    freight_value,
    net_sales,
    CAST(net_sales + freight_value AS DECIMAL(13,2)) AS sales_with_freight,
    order_status
FROM ext.fact_sales;
GO

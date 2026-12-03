/* =====================================================================
   File          : sql/04_external_tables.sql
   Purpose       : External tables over the 5 Gold Parquet folders (logical warehouse:
                   no data is copied, serverless reads the Parquet files in place).
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw (schema ext)
   Run order     : step 4 of 5 (01, 02, 03, 04, 05)
   Prerequisites : 01, 02 and 03 have been run.
   Re-runnable   : yes (drops and re-creates each table)
   Notes         :
     * Column names and types follow docs/dimensional_model_documentation.md and
       notebooks/04_silver_to_gold.ipynb (main, Gold run 2026-11-30).
     * Dim_Customer is one row per customer_unique_id and has NO customer_id column.
     * Each dimension includes its Unknown member (surrogate key = -1).
     * If a query fails with a type/conversion error, compare with the real Parquet schema:
         EXEC sp_describe_first_result_set N'SELECT * FROM OPENROWSET(BULK ''fact_sales/'',
              DATA_SOURCE = ''ds_gold_curated'', FORMAT = ''PARQUET'') AS r';
   ===================================================================== */

/* ---------- ext.dim_date ---------- */
IF OBJECT_ID('ext.dim_date', 'U') IS NOT NULL DROP EXTERNAL TABLE ext.dim_date;
GO
CREATE EXTERNAL TABLE ext.dim_date (
    date_key    INT,
    [date]      DATE,
    [year]      INT,
    [quarter]   INT,
    [month]     INT,
    month_name  VARCHAR(20),
    [day]       INT,
    [weekday]   VARCHAR(20)
)
WITH (LOCATION = 'dim_date/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);
GO

/* ---------- ext.dim_product ---------- */
IF OBJECT_ID('ext.dim_product', 'U') IS NOT NULL DROP EXTERNAL TABLE ext.dim_product;
GO
CREATE EXTERNAL TABLE ext.dim_product (
    product_key         BIGINT,
    product_id          VARCHAR(64),
    category            VARCHAR(100),
    product_weight_g    INT,
    product_length_cm   INT,
    product_height_cm   INT,
    product_width_cm    INT
)
WITH (LOCATION = 'dim_product/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);
GO

/* ---------- ext.dim_customer ---------- */
IF OBJECT_ID('ext.dim_customer', 'U') IS NOT NULL DROP EXTERNAL TABLE ext.dim_customer;
GO
CREATE EXTERNAL TABLE ext.dim_customer (
    customer_key              BIGINT,
    customer_unique_id        VARCHAR(64),
    customer_city             VARCHAR(100),
    customer_state            VARCHAR(10),
    customer_zip_code_prefix  VARCHAR(10)
)
WITH (LOCATION = 'dim_customer/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);
GO

/* ---------- ext.dim_store  (store = Olist seller, design assumption 1 in docs/dimensional_model_documentation.md) ---------- */
IF OBJECT_ID('ext.dim_store', 'U') IS NOT NULL DROP EXTERNAL TABLE ext.dim_store;
GO
CREATE EXTERNAL TABLE ext.dim_store (
    store_key             BIGINT,
    seller_id             VARCHAR(64),
    store_city            VARCHAR(100),
    store_state           VARCHAR(10),
    store_zip_code_prefix VARCHAR(10)
)
WITH (LOCATION = 'dim_store/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);
GO

/* ---------- ext.fact_sales  (grain: one row per order item) ---------- */
IF OBJECT_ID('ext.fact_sales', 'U') IS NOT NULL DROP EXTERNAL TABLE ext.fact_sales;
GO
CREATE EXTERNAL TABLE ext.fact_sales (
    sales_key       BIGINT,
    date_key        INT,
    product_key     BIGINT,
    customer_key    BIGINT,
    store_key       BIGINT,
    order_id        VARCHAR(64),
    order_item_id   INT,
    quantity        INT,
    sales_amount    DECIMAL(12,2),
    freight_value   DECIMAL(12,2),
    net_sales       DECIMAL(12,2),
    order_status    VARCHAR(30)
)
WITH (LOCATION = 'fact_sales/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);
GO

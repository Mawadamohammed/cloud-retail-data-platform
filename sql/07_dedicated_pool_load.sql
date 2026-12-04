/* =====================================================================
   File          : sql/07_dedicated_pool_load.sql
   Purpose       : Physically load the 5 Gold tables into the dedicated SQL pool
                   sqlpoolretail (DW100c). The serverless retail_dw layer only reads
                   Gold Parquet in place; this script copies the data into real
                   warehouse tables (ADR 0010).
   Target        : Azure Synapse Analytics dedicated SQL pool sqlpoolretail (DW100c)
   Prerequisites : Gold exists in 03-curated (notebooks 04 and 05 run, batch
                   2026-01-01). The workspace Managed Identity already has
                   Storage Blob Data Contributor on the lake (docs/security.md).
   Re-runnable   : yes (drops and re-creates every object it owns)
   Editor note   : no GO batch separators and no DROP ... IF EXISTS anywhere
                   (the dedicated pool parser rejects it on every object kind);
                   drops are guarded with catalog views and OBJECT_ID, so the
                   script runs whole or in parts in Synapse Studio
   Parquet notes : a dedicated pool matches Parquet fields by ordinal position
                   (not by name) and reads physical types strictly, so the
                   external tables below are declared in the TRUE FILE ORDER
                   (verified with sp_describe_first_result_set over the files).
                   Parquet DATE columns are stored as int32 days since epoch
                   and must be declared INT, then converted in the CTAS
   Cost note     : run this while the pool is online, then PAUSE the pool right
                   after (ADR 0010). DW100c bills per clock hour.
   ===================================================================== */

/* ---------- 1. Master key and credential: the workspace Managed Identity (no keys, ADR 0002) ----------
   A dedicated SQL pool requires a database master key before any database
   scoped credential can be created. Serverless SQL does not need one. */
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name LIKE '%DatabaseMasterKey%')
    CREATE MASTER KEY;

IF EXISTS (SELECT 1 FROM sys.database_scoped_credentials WHERE name = 'msi_lake') DROP DATABASE SCOPED CREDENTIAL msi_lake;
CREATE DATABASE SCOPED CREDENTIAL msi_lake WITH IDENTITY = 'Managed Service Identity';

/* ---------- 2. External source and format over Gold ---------- */
IF EXISTS (SELECT 1 FROM sys.external_data_sources WHERE name = 'ds_gold_curated') DROP EXTERNAL DATA SOURCE ds_gold_curated;
CREATE EXTERNAL DATA SOURCE ds_gold_curated
WITH (TYPE = HADOOP,
      LOCATION = 'abfss://retail-data@stretaildatalake01.dfs.core.windows.net/03-curated',
      CREDENTIAL = msi_lake);

IF EXISTS (SELECT 1 FROM sys.external_file_formats WHERE name = 'ff_parquet_snappy') DROP EXTERNAL FILE FORMAT ff_parquet_snappy;
CREATE EXTERNAL FILE FORMAT ff_parquet_snappy
WITH (FORMAT_TYPE = PARQUET,
      DATA_COMPRESSION = 'org.apache.hadoop.io.compress.SnappyCodec');

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ext') EXEC('CREATE SCHEMA ext');

/* ---------- 3. External tables over the Gold Parquet folders (true file order) ---------- */
IF EXISTS (SELECT 1 FROM sys.external_tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'ext' AND t.name = 'dim_date') DROP EXTERNAL TABLE ext.dim_date;
CREATE EXTERNAL TABLE ext.dim_date (
    date_key    INT,
    [date]      INT,
    [year]      INT,
    [quarter]   INT,
    [month]     INT,
    month_name  VARCHAR(20),
    [day]       INT,
    [weekday]   VARCHAR(20)
)
WITH (LOCATION = 'dim_date/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);

IF EXISTS (SELECT 1 FROM sys.external_tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'ext' AND t.name = 'dim_product') DROP EXTERNAL TABLE ext.dim_product;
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

IF EXISTS (SELECT 1 FROM sys.external_tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'ext' AND t.name = 'dim_customer') DROP EXTERNAL TABLE ext.dim_customer;
CREATE EXTERNAL TABLE ext.dim_customer (
    customer_key              BIGINT,
    customer_unique_id        VARCHAR(64),
    customer_city             VARCHAR(100),
    customer_state            VARCHAR(10),
    customer_zip_code_prefix  VARCHAR(10)
)
WITH (LOCATION = 'dim_customer/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);

IF EXISTS (SELECT 1 FROM sys.external_tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'ext' AND t.name = 'dim_store') DROP EXTERNAL TABLE ext.dim_store;
CREATE EXTERNAL TABLE ext.dim_store (
    store_key             BIGINT,
    seller_id             VARCHAR(64),
    store_city            VARCHAR(100),
    store_state           VARCHAR(10),
    store_zip_code_prefix VARCHAR(10)
)
WITH (LOCATION = 'dim_store/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);

/* True file order verified with sp_describe_first_result_set (ADR 0010):
   date_key, store_key, customer_key, product_key, sales_key, then the rest. */
IF EXISTS (SELECT 1 FROM sys.external_tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'ext' AND t.name = 'fact_sales') DROP EXTERNAL TABLE ext.fact_sales;
CREATE EXTERNAL TABLE ext.fact_sales (
    date_key        INT,
    store_key       BIGINT,
    customer_key    BIGINT,
    product_key     BIGINT,
    sales_key       BIGINT,
    order_id        VARCHAR(64),
    order_item_id   INT,
    quantity        INT,
    sales_amount    DECIMAL(12,2),
    freight_value   DECIMAL(12,2),
    net_sales       DECIMAL(12,2),
    order_status    VARCHAR(30)
)
WITH (LOCATION = 'fact_sales/', DATA_SOURCE = ds_gold_curated, FILE_FORMAT = ff_parquet_snappy);

/* ---------- 4. CTAS: physical warehouse tables ----------
   Dimensions are REPLICATEd (small, joined often). fact_sales is ROUND_ROBIN:
   at 112,108 rows there is no skew concern and no distribution key is needed.
   All tables get a clustered columnstore index. */
IF OBJECT_ID('dbo.dim_date') IS NOT NULL DROP TABLE dbo.dim_date;
CREATE TABLE dbo.dim_date
WITH (DISTRIBUTION = REPLICATE, CLUSTERED COLUMNSTORE INDEX)
AS SELECT date_key,
          DATEADD(DAY, [date], CAST('1970-01-01' AS DATE)) AS [date],
          [year], [quarter], [month], month_name, [day], [weekday]
FROM ext.dim_date;

IF OBJECT_ID('dbo.dim_product') IS NOT NULL DROP TABLE dbo.dim_product;
CREATE TABLE dbo.dim_product
WITH (DISTRIBUTION = REPLICATE, CLUSTERED COLUMNSTORE INDEX)
AS SELECT * FROM ext.dim_product;

IF OBJECT_ID('dbo.dim_customer') IS NOT NULL DROP TABLE dbo.dim_customer;
CREATE TABLE dbo.dim_customer
WITH (DISTRIBUTION = REPLICATE, CLUSTERED COLUMNSTORE INDEX)
AS SELECT * FROM ext.dim_customer;

IF OBJECT_ID('dbo.dim_store') IS NOT NULL DROP TABLE dbo.dim_store;
CREATE TABLE dbo.dim_store
WITH (DISTRIBUTION = REPLICATE, CLUSTERED COLUMNSTORE INDEX)
AS SELECT * FROM ext.dim_store;

IF OBJECT_ID('dbo.fact_sales') IS NOT NULL DROP TABLE dbo.fact_sales;
CREATE TABLE dbo.fact_sales
WITH (DISTRIBUTION = ROUND_ROBIN, CLUSTERED COLUMNSTORE INDEX)
AS SELECT sales_key,
          date_key,
          product_key,
          customer_key,
          store_key,
          order_id, order_item_id, quantity,
          sales_amount, freight_value, net_sales, order_status
FROM ext.fact_sales;

/* ---------- 5. Validation: physical tables must match the lake ----------
   Expected (Gold, batch 2026-01-01): fact_sales 112,108 rows,
   sales_amount 13,496,408.43, freight_value 2,241,259.09,
   0 fact rows with an Unknown (-1) key.
   The foreign-key joins below are the real content check: row counts and
   totals pass even if a column silently holds another column's values. */
SELECT (SELECT COUNT(*) FROM dbo.fact_sales f JOIN dbo.dim_product  p ON f.product_key  = p.product_key)  AS fk_product,
       (SELECT COUNT(*) FROM dbo.fact_sales f JOIN dbo.dim_customer c ON f.customer_key = c.customer_key) AS fk_customer,
       (SELECT COUNT(*) FROM dbo.fact_sales f JOIN dbo.dim_store    s ON f.store_key    = s.store_key)    AS fk_store,
       (SELECT COUNT(*) FROM dbo.fact_sales f JOIN dbo.dim_date     d ON f.date_key     = d.date_key)     AS fk_date;
-- expect: 112108 on all four

SELECT date_key, [date], [year], [quarter], [month], month_name, [day], weekday
FROM dbo.dim_date WHERE date_key = 20170115;
-- expect: 20170115, 2017-01-15, 2017, 1, 1, January, 15, Sunday

SELECT 'fact_sales' AS tbl, (SELECT COUNT(*) FROM ext.fact_sales) AS lake_rows, (SELECT COUNT(*) FROM dbo.fact_sales) AS warehouse_rows
UNION ALL SELECT 'dim_date',    (SELECT COUNT(*) FROM ext.dim_date),    (SELECT COUNT(*) FROM dbo.dim_date)
UNION ALL SELECT 'dim_product', (SELECT COUNT(*) FROM ext.dim_product), (SELECT COUNT(*) FROM dbo.dim_product)
UNION ALL SELECT 'dim_customer',(SELECT COUNT(*) FROM ext.dim_customer),(SELECT COUNT(*) FROM dbo.dim_customer)
UNION ALL SELECT 'dim_store',   (SELECT COUNT(*) FROM ext.dim_store),   (SELECT COUNT(*) FROM dbo.dim_store);
-- expect: lake_rows = warehouse_rows on all five
-- (112108 / 775 / 32952 / 96097 / 3096 on the 2026-12-04 run)

SELECT SUM(sales_amount) AS total_sales, SUM(freight_value) AS total_freight,
       SUM(CASE WHEN product_key = -1 OR customer_key = -1 OR store_key = -1 OR date_key = -1 THEN 1 ELSE 0 END) AS unknown_key_rows
FROM dbo.fact_sales;
-- expect: 13496408.43, 2241259.09, 0

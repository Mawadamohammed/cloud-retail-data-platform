/* =====================================================================
   File          : sql/sql_validation_checks.sql
   Purpose       : Prove the serverless SQL layer matches the Gold Parquet data.
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw (pool: Built-in)
   Run order     : after 01 to 05
   Prerequisites : 01 to 05 have been run.
   Re-runnable   : yes (read-only checks)
   How           : run the whole block. Every row must say PASS.
   Notes         :
     * Expected values are taken from the Spark side:
         - notebooks/05_gold_reconciliation_tests.ipynb (rows, revenue, freight)
         - docs/insights.md (orders, status mix, category / state / seller spot checks)
     * If Gold is rebuilt with another batch_date, update the expected values here.
   ===================================================================== */

SELECT check_name,
       CAST(expected AS DECIMAL(20,2)) AS expected,
       CAST(actual   AS DECIMAL(20,2)) AS actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
    -- 1) Views return exactly the rows of their external tables
    SELECT 'view = table : fact_sales'  AS check_name, (SELECT COUNT_BIG(*) FROM ext.fact_sales)   AS expected, (SELECT COUNT_BIG(*) FROM bi.vw_fact_sales)   AS actual
    UNION ALL SELECT 'view = table : dim_date',     (SELECT COUNT_BIG(*) FROM ext.dim_date),     (SELECT COUNT_BIG(*) FROM bi.vw_dim_date)
    UNION ALL SELECT 'view = table : dim_product',  (SELECT COUNT_BIG(*) FROM ext.dim_product),  (SELECT COUNT_BIG(*) FROM bi.vw_dim_product)
    UNION ALL SELECT 'view = table : dim_customer', (SELECT COUNT_BIG(*) FROM ext.dim_customer), (SELECT COUNT_BIG(*) FROM bi.vw_dim_customer)
    UNION ALL SELECT 'view = table : dim_store',    (SELECT COUNT_BIG(*) FROM ext.dim_store),    (SELECT COUNT_BIG(*) FROM bi.vw_dim_store)

    -- 2) Primary keys unique (rows - distinct keys = 0)
    UNION ALL SELECT 'PK unique : fact_sales.sales_key', 0, (SELECT COUNT_BIG(*) - COUNT_BIG(DISTINCT sales_key)    FROM ext.fact_sales)
    UNION ALL SELECT 'PK unique : dim_date.date_key',    0, (SELECT COUNT_BIG(*) - COUNT_BIG(DISTINCT date_key)     FROM ext.dim_date)
    UNION ALL SELECT 'PK unique : dim_product',          0, (SELECT COUNT_BIG(*) - COUNT_BIG(DISTINCT product_key)  FROM ext.dim_product)
    UNION ALL SELECT 'PK unique : dim_customer',         0, (SELECT COUNT_BIG(*) - COUNT_BIG(DISTINCT customer_key) FROM ext.dim_customer)
    UNION ALL SELECT 'PK unique : dim_store',            0, (SELECT COUNT_BIG(*) - COUNT_BIG(DISTINCT store_key)    FROM ext.dim_store)

    -- 3) Grain: no duplicate (order_id, order_item_id)
    UNION ALL SELECT 'grain : duplicate order items', 0,
        (SELECT COUNT_BIG(*) FROM (SELECT order_id, order_item_id FROM ext.fact_sales
                                   GROUP BY order_id, order_item_id HAVING COUNT(*) > 1) AS x)

    -- 4) Referential integrity: fact rows with no matching dimension row
    UNION ALL SELECT 'FK orphans : product',  0, (SELECT COUNT_BIG(*) FROM ext.fact_sales f LEFT JOIN ext.dim_product  d ON d.product_key  = f.product_key  WHERE d.product_key  IS NULL)
    UNION ALL SELECT 'FK orphans : customer', 0, (SELECT COUNT_BIG(*) FROM ext.fact_sales f LEFT JOIN ext.dim_customer d ON d.customer_key = f.customer_key WHERE d.customer_key IS NULL)
    UNION ALL SELECT 'FK orphans : store',    0, (SELECT COUNT_BIG(*) FROM ext.fact_sales f LEFT JOIN ext.dim_store    d ON d.store_key    = f.store_key    WHERE d.store_key    IS NULL)
    UNION ALL SELECT 'FK orphans : date',     0, (SELECT COUNT_BIG(*) FROM ext.fact_sales f LEFT JOIN ext.dim_date     d ON d.date_key     = f.date_key     WHERE d.date_key     IS NULL)

    -- 5) Exactly one Unknown member (-1) per dimension, and no fact row points to it
    UNION ALL SELECT 'unknown member : dim_product',  1, (SELECT COUNT_BIG(*) FROM ext.dim_product  WHERE product_key  = -1)
    UNION ALL SELECT 'unknown member : dim_customer', 1, (SELECT COUNT_BIG(*) FROM ext.dim_customer WHERE customer_key = -1)
    UNION ALL SELECT 'unknown member : dim_store',    1, (SELECT COUNT_BIG(*) FROM ext.dim_store    WHERE store_key    = -1)
    UNION ALL SELECT 'unknown member : dim_date',     1, (SELECT COUNT_BIG(*) FROM ext.dim_date     WHERE date_key     = -1)
    UNION ALL SELECT 'fact rows -> Unknown key (any)', 0,
        (SELECT COUNT_BIG(*) FROM ext.fact_sales WHERE product_key = -1 OR customer_key = -1 OR store_key = -1 OR date_key = -1)

    -- 6) Totals = Spark reconciliation (notebook 05, Gold run 2026-11-30)
    UNION ALL SELECT 'fact_sales rows = 112,108',            112108,      (SELECT COUNT_BIG(*)            FROM ext.fact_sales)
    UNION ALL SELECT 'sum(sales_amount) = 13,496,408.43',    13496408.43, (SELECT SUM(sales_amount)       FROM ext.fact_sales)
    UNION ALL SELECT 'sum(freight_value) = 2,241,259.09',    2241259.09,  (SELECT SUM(freight_value)      FROM ext.fact_sales)
    UNION ALL SELECT 'sum(net_sales) = sum(sales_amount)',   (SELECT SUM(sales_amount) FROM ext.fact_sales), (SELECT SUM(net_sales) FROM ext.fact_sales)
    UNION ALL SELECT 'distinct orders = 98,205',             98205,       (SELECT COUNT_BIG(DISTINCT order_id) FROM ext.fact_sales)
    UNION ALL SELECT 'delivered items = 110,197',            110197,      (SELECT COUNT_BIG(*) FROM ext.fact_sales WHERE order_status = 'delivered')

    -- 7) Spot checks against docs/insights.md (through the [bi] views)
    UNION ALL SELECT 'revenue 2017-11 = 1,003,862.14', 1003862.14,
        (SELECT SUM(f.net_sales) FROM bi.vw_fact_sales f JOIN bi.vw_dim_date d ON d.date_key = f.date_key WHERE d.year_month = '2017-11')
    UNION ALL SELECT 'revenue health_beauty = 1,255,695.13', 1255695.13,
        (SELECT SUM(f.net_sales) FROM bi.vw_fact_sales f JOIN bi.vw_dim_product p ON p.product_key = f.product_key WHERE p.category = 'health_beauty')
    UNION ALL SELECT 'revenue customer state SP = 5,167,080.60', 5167080.60,
        (SELECT SUM(f.net_sales) FROM bi.vw_fact_sales f JOIN bi.vw_dim_customer c ON c.customer_key = f.customer_key WHERE c.customer_state = 'SP')
    UNION ALL SELECT 'top seller revenue = 229,237.63', 229237.63,
        (SELECT MAX(x.rev) FROM (SELECT SUM(net_sales) AS rev FROM bi.vw_fact_sales GROUP BY store_key) x)

    -- 8) Internal consistency of the analytical queries
    UNION ALL SELECT 'sum by month = total revenue',
        (SELECT SUM(net_sales) FROM bi.vw_fact_sales),
        (SELECT SUM(m.rev) FROM (SELECT SUM(f.net_sales) AS rev FROM bi.vw_fact_sales f
                                 JOIN bi.vw_dim_date d ON d.date_key = f.date_key GROUP BY d.year_month) m)
    UNION ALL SELECT 'sum by category = total revenue',
        (SELECT SUM(net_sales) FROM bi.vw_fact_sales),
        (SELECT SUM(c.rev) FROM (SELECT SUM(f.net_sales) AS rev FROM bi.vw_fact_sales f
                                 JOIN bi.vw_dim_product p ON p.product_key = f.product_key GROUP BY p.category) c)
) AS t
ORDER BY CASE WHEN expected = actual THEN 1 ELSE 0 END, check_name;   -- failures first

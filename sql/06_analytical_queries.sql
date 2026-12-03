/* =====================================================================
   File          : sql/06_analytical_queries.sql
   Purpose       : The 6 business questions, answered on top of the [bi] views.
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw
   Run order     : after 01 to 05
   Prerequisites : 01 to 05 have been run.
   Re-runnable   : yes (read-only queries)
   Notes         :
     * Measures: revenue = net_sales (= item price, design assumption 2 in
       docs/dimensional_model_documentation.md); canceled orders are already excluded
       from Fact_Sales (design assumption 3 in the same document).
     * Run each query separately (select it, then Run).
     * Expected values below come from docs/insights.md (Spark run on Gold, 2026-11-30):
       the SQL results must match them. A difference means a bug in the SQL layer or that Gold changed.
   ===================================================================== */

/* ---------------------------------------------------------------------
   Q1. What are the top 10 selling products?   (ranked by revenue)
   Olist has no product name, so a product is identified by product_id + category.
   Expected: 10 rows, revenue descending. (Product-level ranking is not in insights.md;
   cross-check with the category totals in Q6.)
   --------------------------------------------------------------------- */
SELECT TOP 10
    p.product_id,
    p.category,
    SUM(f.net_sales)            AS total_revenue,
    SUM(f.quantity)             AS units_sold,
    COUNT(DISTINCT f.order_id)  AS orders
FROM bi.vw_fact_sales  AS f
JOIN bi.vw_dim_product AS p ON p.product_key = f.product_key
GROUP BY p.product_id, p.category
ORDER BY total_revenue DESC, p.product_id;

/* Q1b (variant). Top 10 products by units sold */
SELECT TOP 10
    p.product_id,
    p.category,
    SUM(f.quantity)   AS units_sold,
    SUM(f.net_sales)  AS total_revenue
FROM bi.vw_fact_sales  AS f
JOIN bi.vw_dim_product AS p ON p.product_key = f.product_key
GROUP BY p.product_id, p.category
ORDER BY units_sold DESC, p.product_id;


/* ---------------------------------------------------------------------
   Q2. What is the monthly revenue?
   (If any fact row pointed to the Unknown date it would show with year = NULL.)
   Expected: 24 rows (2016: Sep, Oct, Dec only; 2017: all 12 months; 2018: Jan-Sep).
   Spot checks: 2016-09 = 207.86 | 2017-11 = 1,003,862.14 (peak, 7,421 orders) | 2018-09 = 145.00
   Sum of all months = 13,496,408.43 | sum of orders = 98,205
   --------------------------------------------------------------------- */
SELECT
    d.[year],
    d.[month],
    d.year_month,
    SUM(f.net_sales)            AS monthly_revenue,
    COUNT(DISTINCT f.order_id)  AS orders
FROM bi.vw_fact_sales AS f
JOIN bi.vw_dim_date   AS d ON d.date_key = f.date_key
GROUP BY d.[year], d.[month], d.year_month
ORDER BY d.[year], d.[month];


/* ---------------------------------------------------------------------
   Q3. Which stores generate the highest sales?   (store = Olist seller) - top 10
   Expected: rank 1 = guariba (SP) 229,237.63 / 1,131 orders; rank 2 = lauro de freitas (BA) 222,776.05;
   top-10 together = 1,781,770.06 (13.20 percent of revenue). Three 'sao paulo' rows are different sellers.
   --------------------------------------------------------------------- */
SELECT TOP 10
    s.seller_id                 AS store_id,
    s.store_city,
    s.store_state,
    s.store_region,
    SUM(f.net_sales)            AS total_revenue,
    COUNT(DISTINCT f.order_id)  AS orders,
    SUM(f.quantity)             AS units_sold
FROM bi.vw_fact_sales AS f
JOIN bi.vw_dim_store  AS s ON s.store_key = f.store_key
GROUP BY s.seller_id, s.store_city, s.store_state, s.store_region
ORDER BY total_revenue DESC, s.seller_id;


/* ---------------------------------------------------------------------
   Q4. What are the sales trends by year?   (with year-over-year growth)
   Note: the extract covers Sep-2016 to Sep-2018, so 2016 and 2018 are partial years -
   YoY growth for them is not like-for-like.
   Expected revenue: 2016 = 46,733.75 | 2017 = 6,108,492.27 | 2018 = 7,341,182.41 (sum 13,496,408.43)
   --------------------------------------------------------------------- */
WITH yearly AS (
    SELECT
        d.[year],
        SUM(f.net_sales)            AS revenue,
        COUNT(DISTINCT f.order_id)  AS orders,
        SUM(f.quantity)             AS units_sold
    FROM bi.vw_fact_sales AS f
    JOIN bi.vw_dim_date   AS d ON d.date_key = f.date_key
    GROUP BY d.[year]
)
SELECT
    [year],
    revenue,
    orders,
    units_sold,
    LAG(revenue) OVER (ORDER BY [year]) AS previous_year_revenue,
    CAST(100.0 * (revenue - LAG(revenue) OVER (ORDER BY [year]))
         / NULLIF(LAG(revenue) OVER (ORDER BY [year]), 0) AS DECIMAL(12,2)) AS yoy_growth_pct
FROM yearly
ORDER BY [year];


/* ---------------------------------------------------------------------
   Q5. What is the average transaction value?
   Transaction = one order (order_id); an order can have several item rows.
   Expected: revenue 13,496,408.43 | orders 98,205 | avg_order_value 137.43
             | avg_order_value_incl_freight 160.25 (freight total 2,241,259.09)
   --------------------------------------------------------------------- */
SELECT
    SUM(net_sales)                                                             AS total_revenue,
    COUNT(DISTINCT order_id)                                                   AS total_orders,
    CAST(SUM(net_sales) * 1.0 / NULLIF(COUNT(DISTINCT order_id), 0)
         AS DECIMAL(12,2))                                                     AS avg_order_value,
    CAST(SUM(sales_with_freight) * 1.0 / NULLIF(COUNT(DISTINCT order_id), 0)
         AS DECIMAL(12,2))                                                     AS avg_order_value_incl_freight
FROM bi.vw_fact_sales;


/* ---------------------------------------------------------------------
   Q6. Which product categories perform best?   (revenue, units, share of total)
   Expected top 3: health_beauty 1,255,695.13 (9.30 pct, 9,634 items) | watches_gifts 1,198,185.21 (8.88)
                   | bed_bath_table 1,035,964.06 (7.68, 11,097 items). Top 10 together = 62.36 pct.
   --------------------------------------------------------------------- */
SELECT
    p.category,
    SUM(f.net_sales)            AS total_revenue,
    SUM(f.quantity)             AS units_sold,
    COUNT(DISTINCT f.order_id)  AS orders,
    CAST(100.0 * SUM(f.net_sales) / NULLIF(SUM(SUM(f.net_sales)) OVER (), 0)
         AS DECIMAL(6,2))       AS revenue_share_pct
FROM bi.vw_fact_sales  AS f
JOIN bi.vw_dim_product AS p ON p.product_key = f.product_key
GROUP BY p.category
ORDER BY total_revenue DESC;

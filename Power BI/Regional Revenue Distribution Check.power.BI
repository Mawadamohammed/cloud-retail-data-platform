SELECT
    region,
    ROUND(SUM(revenue_amount) / 1000000.0, 2) AS revenue_millions,
    ROUND(SUM(revenue_amount) * 100.0 /
          SUM(SUM(revenue_amount)) OVER (), 2) AS pct_share
FROM gold.vw_sales_by_region
GROUP BY region
ORDER BY revenue_millions DESC;

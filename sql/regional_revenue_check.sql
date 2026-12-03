-- Regional revenue distribution (seller region), Synapse Serverless SQL, database retail_dw
SELECT
    s.store_region AS region,
    ROUND(SUM(f.net_sales) / 1000000.0, 2) AS revenue_millions,
    ROUND(SUM(f.net_sales) * 100.0 /
          SUM(SUM(f.net_sales)) OVER (), 2) AS pct_share
FROM bi.vw_fact_sales AS f
JOIN bi.vw_dim_store  AS s ON s.store_key = f.store_key
GROUP BY s.store_region
ORDER BY revenue_millions DESC;

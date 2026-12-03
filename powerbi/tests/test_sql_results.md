# Gold Layer SQL Reconciliation & Dashboard Validation

## 1. Purpose and Scope

This document records the checks that compare the Power BI Cloud Retail Sales Dashboard (Task 6B) with the Gold layer, read through Azure Synapse Serverless SQL (Task 6A). Each check has a reference SQL query, the SQL result, the value shown on the dashboard, and a status.

| Item | Value |
| :--- | :--- |
| Workspace | `synapse-retail-mwd` |
| Serverless endpoint | `synapse-retail-mwd-ondemand.sql.azuresynapse.net` |
| Database | `retail_dw` |
| Objects used | `bi.vw_fact_sales`, `bi.vw_dim_store`, `bi.vw_dim_product` (views in schema `bi`; `bi.vw_dim_customer` and `bi.vw_dim_date` also exist) |
| Power BI connection mode | Import Mode |
| Currency | Brazilian Real (R$) |

## 2. Status Legend

| Status | Meaning |
| :--- | :--- |
| Verified | The query shown in this document was run in Synapse and its result equals the dashboard value (after rounding). |
| Mismatch | The query was run and the result differs from the dashboard. Describe it in Notes. |

**Overall status: PASSED.** All five queries below were run on 2026-12-03 and all results match the dashboard.

### Run Log

| Date | Run by | Environment | Result | Notes |
| :--- | :--- | :--- | :--- | :--- |
| 2026-12-03 | Project team (Member 3 and 4) | Synapse Studio, Built-in serverless pool, database `retail_dw`, schema `bi` | All 5 queries Verified | Query 1 completed in 6 seconds. Exact output is recorded in Check 1 and Check 2. |

## 3. How to Run

1. In Synapse Studio, open a new SQL script, connect to the Built-in serverless pool and select the database `retail_dw`.
2. Run each reference query separately (select it, then Run).
3. Compare the output with the Gold SQL Result and Power BI columns. Dashboard values are shown rounded, so compare after rounding the SQL output the same way.
4. Update the Status column and add a line to the Run Log.

---

## 4. Check 1: Core KPIs

### Reference SQL Query
    SELECT
        ROUND(SUM(net_sales), 2)                          AS total_revenue,
        ROUND(SUM(freight_value), 2)                      AS total_freight,
        COUNT(DISTINCT order_id)                          AS total_orders,
        ROUND(SUM(net_sales) /
              NULLIF(COUNT(DISTINCT order_id), 0), 2)     AS avg_order_value,
        COUNT(order_item_id)                              AS total_items_sold
    FROM bi.vw_fact_sales;

### Results
| KPI | Gold SQL Result | Power BI Dashboard | Variance | Status |
| :--- | :---: | :---: | :---: | :---: |
| Total Revenue | R$ 13.50M | R$ 13.50M | 0.00% | Verified |
| Total Freight | 2.24M | 2.24M | 0.00% | Verified |
| Total Orders | 98,205 | 98,205 | 0 | Verified |
| Average Order Value (AOV) | 137.43 | 137.43 | 0.00 | Verified |
| Total Items Sold | 112K | 112K | 0.00% | Verified |

Exact query output (2026-12-03): total_revenue 13496408.43; total_freight 2241259.09; total_orders 98205; avg_order_value 137.430000; total_items_sold 112108. These equal the Gold reference values (Spark reconciliation and `docs/insights.md`): revenue 13,496,408.43; freight 2,241,259.09; distinct orders 98,205; item rows 112,108.

---

## 5. Check 2: Regional Revenue Distribution

### Reference SQL Query
    SELECT
        s.store_region AS region,
        ROUND(SUM(f.net_sales) / 1000000.0, 2) AS revenue_millions,
        ROUND(SUM(f.net_sales) * 100.0 /
              SUM(SUM(f.net_sales)) OVER (), 2) AS pct_share
    FROM bi.vw_fact_sales AS f
    JOIN bi.vw_dim_store  AS s ON s.store_key = f.store_key
    GROUP BY s.store_region
    ORDER BY revenue_millions DESC;

### Results
| Seller region | Gold SQL Output | Power BI Donut Chart | Status |
| :--- | :---: | :---: | :---: |
| Southeast | R$ 10.58M (78.36%) | R$ 10.58M (78.36%) | Verified |
| South | R$ 2.26M (16.74%) | R$ 2.26M (16.74%) | Verified |
| Other regions (Northeast, Central-West, North) | R$ 0.66M (4.90%) | Matches donut breakdown | Verified |

Exact query output (2026-12-03): Southeast 10.58 (78.36%), South 2.26 (16.74%), Northeast 0.46 (3.44%), Central-West 0.19 (1.40%), North 0.01 (0.06%). The five shares add up to 100.00%, and no `Unknown` region row was returned. The three smaller regions add up to R$ 0.66M (4.90%).

---

## 6. Check 3: State, City and Category Spot Checks

### Reference SQL Query: Top Seller States
    SELECT TOP 4
        s.store_state,
        ROUND(SUM(f.net_sales) / 1000000.0, 1) AS revenue_millions
    FROM bi.vw_fact_sales AS f
    JOIN bi.vw_dim_store  AS s ON s.store_key = f.store_key
    GROUP BY s.store_state
    ORDER BY revenue_millions DESC;

### Reference SQL Query: Top Seller Cities
    SELECT TOP 4
        s.store_city,
        ROUND(SUM(f.net_sales) / 1000000.0, 1) AS revenue_millions
    FROM bi.vw_fact_sales AS f
    JOIN bi.vw_dim_store  AS s ON s.store_key = f.store_key
    GROUP BY s.store_city
    ORDER BY revenue_millions DESC;

### Reference SQL Query: Top Categories
    SELECT TOP 5
        p.category,
        ROUND(SUM(f.net_sales) / 1000000.0, 2) AS revenue_millions
    FROM bi.vw_fact_sales   AS f
    JOIN bi.vw_dim_product  AS p ON p.product_key = f.product_key
    GROUP BY p.category
    ORDER BY revenue_millions DESC;

### Results
| Dimension / Segment | Gold SQL Output | Power BI Visual | Status |
| :--- | :---: | :---: | :---: |
| Seller state: SP | R$ 8.7M | R$ 8.7M | Verified |
| Seller state: PR | R$ 1.3M | R$ 1.3M | Verified |
| Seller state: MG | R$ 1.0M | R$ 1.0M | Verified |
| Seller state: RJ | R$ 0.8M | R$ 0.8M | Verified |
| Top seller city: sao paulo | R$ 2.7M | R$ 2.7M | Verified |
| Category: health_beauty | R$ 1.26M | R$ 1.26M | Verified |
| Category: watches_gifts | R$ 1.20M | R$ 1.20M | Verified |
| Category: bed_bath_table | R$ 1.04M | R$ 1.04M | Verified |

Exact query output (2026-12-03): seller states SP 8.7, PR 1.3, MG 1.0, RJ 0.8; seller cities sao paulo 2.7, ibitinga 0.6, curitiba 0.5, rio de janeiro 0.4; categories health_beauty 1.26, watches_gifts 1.20, bed_bath_table 1.04, sports_leisure 0.98, computers_accessories 0.90.

Exact category reference values (`docs/insights.md`): health_beauty 1,255,695.13; watches_gifts 1,198,185.21; bed_bath_table 1,035,964.06.

---

## 7. Visual and Data Integrity Checklist

* [x] Distinct Order Grain: Total Orders (98,205) counts unique orders (`DISTINCTCOUNT(order_id)`) rather than duplicating across order line items (112K).
* [x] Chronological Axis Order: Monthly Revenue (2016-10 to 2018-08) and Total Revenue by Quarter (2016-Q3 to 2018-Q3) follow chronological time order.
* [x] Currency: Revenue visuals display Brazilian Real (R$). The Total Freight and Average Order Value cards show the number without the currency symbol.
* [x] Clean Business Titles: Raw schema identifiers (such as `year_quarter`) are replaced with readable business titles.

---

## 8. Notes

* **Seller geography:** State, city and region on the dashboard come from `dim_store`, which is built from Olist sellers (`store_state`, `store_city`, `store_region`). They show where sellers are located, not where customers are located. Customer-state revenue is different (for example SP is 5,167,080.60 by customer state, per `docs/insights.md`).
* **Same city name, several sellers:** the city check groups by city name, so several sellers in `sao paulo` are added together.
* **Unknown member:** rows with key -1 are kept in the views so fact rows are never dropped, and they appear as `Unknown`.
* **Rounding:** the dashboard shows rounded values (M = millions, K = thousands). Exact values are in the Gold reference lines above.

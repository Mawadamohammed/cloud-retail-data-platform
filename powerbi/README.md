# Power BI Reporting & QA (Member 6B)

This folder holds the Power BI reporting layer and documentation built on top of the Gold Star Schema (fact_sales, dim_product, dim_customer, dim_store, and dim_date) from the Olist Brazilian E-Commerce dataset.

## How the Model Is Set Up
- Grain: Each row in fact_sales represents an order item (order_id + order_item_id), with canceled orders excluded so sales and order counts stay aligned with the Gold layer.
- Relationships & Unknown Keys: Dimensions link to fact_sales on a one-to-many (1:*) single-direction filter path. Dimension tables keep a -1 (Unknown) member so unmatched or missing attributes don't drop rows or distort revenue and freight totals.
- Layout & Visuals: Kept consistent across pages using a soft neutral canvas (#F1F5F9), clean white cards (#FFFFFF) with light borders (#E2E8F0) and rounded corners, visible Data labels, and months ordered chronologically (month ascending) instead of by value or alphabet.

## Pages in the Report
1. **Sales Overview (sales overview):** Top KPI cards (Total Revenue, Total Orders, Total Freight, Total Items Sold, and Average Order Value) alongside revenue breakdowns by year and order status.
2. **Product Analysis (product analysis):** Compares revenue (Total Revenue) and units sold (Total Items Sold) across product categories (category).
3. **Store Analysis (store analysis):** Shows revenue distribution across states (store_state) and cities (store_city).
4. **Time Analysis (time analysis):** Tracks monthly revenue over time in calendar order alongside quarterly (quarter) totals.

## DAX Measures (Key Measures)
All core calculations live in a single Key Measures table:

| Measure | DAX | What It Tracks |
|---|---|---|
| Total Revenue | SUM(fact_sales[sales_amount]) | Total gross revenue across included order items |
| Net Sales | SUM(fact_sales[net_sales]) | Net sales from fact_sales |
| Total Freight | SUM(fact_sales[freight_value]) | Total shipping / freight cost |
| Total Orders | DISTINCTCOUNT(fact_sales[order_id]) | Count of distinct orders |
| Total Items Sold | SUM(fact_sales[quantity]) | Total quantity sold |
| Average Order Value | DIVIDE([Total Revenue], [Total Orders], 0) | Average revenue per order (137.43) |
| Total Customers | DISTINCTCOUNT(fact_sales[customer_key]) | Count of distinct customers in fact_sales |

## Baseline Numbers Checked
- **fact_sales rows:** 112,108
- **Total Revenue (sales_amount):** 13,496,408.43 (13.50M)
- **Net Sales (net_sales):** 13,496,408.43
- **Total Freight (freight_value):** 2,241,259.09 (2.24M)
- Total Orders: 98,205 (98K)
- Average Order Value (AOV): 137.43

## Files in This Deliverable
- powerbi/README.md — Notes on the model, DAX measures, and report pages.
- powerbi/retail_sales_dashboard.pbix — Power BI report file containing the data model, measures, and all four pages.
- powerbi/dashboard_screenshots/ — Screenshots of each page for quick review.
- tests/test_sql_results.md — Reconciliation and QA checks against Gold totals.

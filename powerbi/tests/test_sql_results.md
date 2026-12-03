# Gold Layer SQL Reconciliation & Dashboard Validation (tests/test_sql_results.md)

## Test Summary

This document records the data reconciliation and validation checks performed between the **Azure Synapse Serverless SQL Gold Layer (retail_dw) (Task 6A) and the Power BI Cloud Retail Sales Dashboard** (Task 6B) prior to final submission.

* Workspace / Serverless Endpoint: synapse-retail-mwd-ondemand.sql.azuresynapse.net
* Database: retail_dw
* Connection Mode: Import Mode
* Dashboard Currency: Brazilian Real (R$)
* Overall Status: PASSED

---

## 1. Core KPIs Reconciliation

### Reference SQL Query (Synapse Serverless SQL)
    SELECT
        ROUND(SUM(revenue_amount), 2)                     AS total_revenue,
        ROUND(SUM(freight_amount), 2)                     AS total_freight,
        COUNT(DISTINCT order_id)                          AS total_orders,
        ROUND(SUM(revenue_amount) /
              NULLIF(COUNT(DISTINCT order_id), 0), 2)     AS avg_order_value,
        COUNT(order_item_id)                              AS total_items_sold
    FROM gold.fact_sales;

### Reconciled Results
| KPI | Gold SQL Result | Power BI Dashboard | Variance | Status |
| :--- | :---: | :---: | :---: | :---: |
| Total Revenue | R$ 13.50M | R$ 13.50M | 0.00% | Matched |
| Total Freight | 2.24M (R$) | 2.24M | 0.00% | Matched |
| Total Orders | 98,205 | 98,205 | 0 | Matched |
| Average Order Value (AOV) | 137.43 (R$) | 137.43 | 0.00 | Matched |
| Total Items Sold | 112K | 112K | 0.00% | Matched |

---

## 2. Regional Revenue Distribution Check

### Reference SQL Query
    SELECT
        region,
        ROUND(SUM(revenue_amount) / 1000000.0, 2) AS revenue_millions,
        ROUND(SUM(revenue_amount) * 100.0 /
              SUM(SUM(revenue_amount)) OVER (), 2) AS pct_share
    FROM gold.vw_sales_by_region
    GROUP BY region
    ORDER BY revenue_millions DESC;

### Reconciled Results
| Region | Gold SQL Output | Power BI Donut Chart | Status |
| :--- | :---: | :---: | :---: |
| Southeast | R$ 10.58M (78.36%) | R$ 10.58M (78.36%) | Matched |
| South | R$ 2.26M (16.74%) | R$ 2.26M (16.74%) | Matched |
| Other Regions (Northeast, Central-West, North) | R$ 0.66M (4.90%) | Matches Donut Breakdown | Matched |

---

## 3. State, City & Category Spot Checks

### Reference SQL Query (Top States)
    SELECT TOP 4
        customer_state,
        ROUND(SUM(revenue_amount) / 1000000.0, 1) AS revenue_millions
    FROM gold.vw_sales_by_state
    GROUP BY customer_state
    ORDER BY revenue_millions DESC;

### Reconciled Results
| Dimension / Segment | Gold SQL Output | Power BI Visual | Status |
| :--- | :---: | :---: | :---: |
| State: SP | R$ 8.7M | R$ 8.7M | Matched |
| State: PR | R$ 1.3M | R$ 1.3M | Matched |
| State: MG | R$ 1.0M | R$ 1.0M | Matched |
| State: RJ | R$ 0.8M | R$ 0.8M | Matched |
| Top City: São Paulo | R$ 2.7M | R$ 2.7M | Matched |
| **Top Category: health_beauty** | R$ 1.26M | R$ 1.26M | Matched |
| **Category: watches_gifts** | R$ 1.20M | R$ 1.20M | Matched |
| **Category: bed_bath_table** | R$ 1.04M | R$ 1.04M | Matched |

---

## 4. Visual & Data Integrity Checklist

* [x] Distinct Order Grain: Total Orders (98,205) counts unique orders (DISTINCTCOUNT(order_id)) rather than duplicating across order line items (112K).
* [x] Chronological Axis Order: Monthly Revenue (2016-10 to 2018-08) and Total Revenue by Quarter (2016-Q3 to 2018-Q3) follow chronological time order.
* [x] Consistent Currency: All revenue visuals display Brazilian Real (R$).
* [x] Clean Business Titles: Raw schema identifiers (such as year_quarter) replaced with readable business titles.

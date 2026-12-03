# Cloud Retail Sales Analytics & BI Platform (Olist Dataset)

An end-to-end cloud data engineering and business intelligence solution built on the Olist Brazilian E-Commerce dataset. It connects Azure Data Lake Storage Gen2, **Azure Synapse Analytics Serverless SQL (`retail_dw`)** and **Power BI Desktop**.

This folder covers the consumption layer: SQL access to the Gold layer (Task 6A), and the executive dashboard with its SQL reconciliation checks (Task 6B). The dashboard reports revenue, order volume, seller geography and product category trends for September 2016 to September 2018.

---

## Dashboard Preview

![Cloud Retail Sales Dashboard](dashboard_screenshot.png)

---

## Solution Architecture

    Olist E-Commerce Dataset
               │
               ▼
    Azure Data Lake Gen2 (stretaildatalake01: Bronze / Silver / Gold layers)
               │
               ▼
    Azure Synapse Serverless SQL Pool (retail_dw)
    Endpoint: synapse-retail-mwd-ondemand.sql.azuresynapse.net
               │  (Import Mode)
               ▼
    Power BI Desktop: Cloud Retail Sales Dashboard

---

## Executive KPIs Overview

Headline KPIs are reconciled against the Synapse SQL Gold layer (`retail_dw`). All monetary values are in Brazilian Real (R$), the currency of the Olist dataset. The dashboard shows the R$ symbol on the revenue visuals; the Total Freight and Average Order Value cards show the number without the symbol.

| KPI | Value | Analytical Definition |
| :--- | :---: | :--- |
| Total Revenue | R$ 13.50M | Gross sales revenue across customer orders |
| Total Freight | 2.24M | Total shipping and freight charges collected |
| Total Orders | 98,205 | Distinct count of unique orders (`DISTINCTCOUNT(order_id)`) |
| Average Order Value (AOV) | 137.43 | Average order revenue per unique order |
| Total Items Sold | 112K | Total quantity of individual line items sold |

---

## Dashboard Highlights

* **Executive KPI Cards and Year Slicer:** Total Revenue (R$ 13.50M), Total Freight (2.24M), Total Orders (98,205), Average Order Value (137.43) and Total Items Sold (112K), with an interactive year slicer (2016, 2017, 2018).
* **Total Revenue by Year:** 2016 R$ 0.05M, 2017 R$ 6.11M, 2018 R$ 7.34M.
* **Monthly Revenue (Sep 2016 to Sep 2018):** Time-series line chart sorted chronologically (2016-10 to 2018-08 on the visible axis).
* **Total Revenue by City:** Horizontal bar chart of seller cities, led by **sao paulo (R$ 2.7M), ibitinga (R$ 0.6M), curitiba (R$ 0.5M) and rio de janeiro (R$ 0.4M)**.
* **Total Revenue by Quarter:** Quarterly column chart from 2016-Q3 to 2018-Q3.
* **Total Revenue by State:** Column chart of seller states, led by **SP (R$ 8.7M), PR (R$ 1.3M), MG (R$ 1.0M) and RJ (R$ 0.8M)**.
* **Total Revenue by Category:** Treemap of product categories, led by health_beauty (R$ 1.26M), watches_gifts (R$ 1.20M), bed_bath_table (R$ 1.04M), sports_leisure (R$ 0.98M) and computers_accessories (R$ 0.90M).
* **Total Revenue by Region:** Donut chart of seller regions: Southeast R$ 10.58M (78.36%) and South R$ 2.26M (16.74%) out of R$ 13.50M.

City, state and region are taken from the store dimension (`dim_store`), which is built from Olist sellers. They describe where sellers are located, not where customers are located.

September to December 2016 and September 2018 are edge months of the dataset with very few orders (see `docs/insights.md` in the repository root), so they should not be read as trends.

---

## Data Model

![Power BI data model](data_model_view.png)

The model is a star schema: `fact_sales` is related one-to-many to `dim_store`, `dim_product`, `dim_customer` and `dim_date`. The report measures are kept in a separate `key measure` table.

---

## Quality & BI Improvements Completed

1. **Chronological Time-Series Ordering:** Monthly Revenue is sorted by year-month instead of by metric value, so real peaks and dips are visible.
2. **Business-Friendly Titles:** Raw column identifiers (for example `year_quarter`) were replaced with clear titles (for example "Total Revenue by Quarter").
3. **Currency Formatting:** Revenue visuals use Brazilian Real (R$) instead of $.
4. **Gold Layer Order Reconciliation:** The unique order count (98,205) is verified with `DISTINCTCOUNT(order_id)` to prevent line-item fan-out inflation.

---

## Validation

* [`tests/test_sql_results.md`](tests/test_sql_results.md): reconciliation of the dashboard against the Gold layer.
* [`../sql/regional_revenue_check.sql`](../sql/regional_revenue_check.sql): the regional revenue reference query.

---

## Repository Structure

    ├── README.md
    ├── powerbi/
    │   ├── README.md
    │   ├── retail_sales_dashboard.pbix
    │   ├── dashboard_screenshot.png
    │   ├── data_model_view.png
    │   └── tests/
    │       └── test_sql_results.md
    └── sql/
        └── regional_revenue_check.sql

---

## Setup & Refresh Instructions

1. **Firewall / Networking:** Add your current public IP address under Networking in the Azure Synapse workspace (`synapse-retail-mwd`) before refreshing data.
2. **Open Report:** Open `retail_sales_dashboard.pbix` from this folder in Power BI Desktop.
3. **Authenticate & Refresh:** Verify credentials for `synapse-retail-mwd-ondemand.sql.azuresynapse.net` / `retail_dw`, then click Refresh (Import Mode).

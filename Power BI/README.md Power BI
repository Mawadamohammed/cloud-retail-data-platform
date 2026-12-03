# Cloud Retail Sales Analytics & BI Platform (Olist Dataset)

An end-to-end Cloud Data Engineering & Business Intelligence solution built on the Olist Brazilian E-Commerce Dataset, integrating Azure Data Lake Storage Gen2, **Azure Synapse Analytics Serverless SQL (retail_dw), and Power BI Desktop**.

The platform covers data ingestion and warehouse modeling (Task 6A) alongside executive analytics, dashboard design, and SQL reconciliation (Task 6B), delivering actionable insights into revenue performance, order volume, geographical distribution, and product category trends across September 2016 – September 2018.

---

## Solution Architecture

    Olist E-Commerce Dataset
               │
               ▼
    Azure Data Lake Gen2 (stretaildatalake01 — Bronze / Silver / Gold Layers)
               │
               ▼
    Azure Synapse Serverless SQL Pool (retail_dw)
    Endpoint: synapse-retail-mwd-ondemand.sql.azuresynapse.net
    Spark Pool: sparkretail (Auto-Pause: 3 mins)
               │  (Import Mode)
               ▼
    Power BI Desktop — Cloud Retail Sales Dashboard

---

## Executive KPIs Overview

All headline KPIs are reconciled against the Synapse SQL Gold layer (retail_dw) and formatted consistently in **Brazilian Real (R$)**:

| KPI | Value | Analytical Definition |
| :--- | :---: | :--- |
| Total Revenue | R$ 13.50M | Gross sales revenue across customer orders (R$) |
| Total Freight | 2.24M | Total shipping and freight charges collected (R$) |
| Total Orders | 98,205 | Distinct count of unique orders (DISTINCTCOUNT(order_id)) |
| Average Order Value (AOV) | 137.43 | Average order revenue (R$) per unique order |
| Total Items Sold | 112K | Total quantity of individual line items sold |

---

## Dashboard Highlights (Cloud Retail Sales Dashboard)

* Executive KPI Cards & Year Slicer: Displays Total Revenue (R$ 13.50M), Total Freight (2.24M), Total Orders (98,205), Average Order Value (137.43), and Total Items Sold (112K), paired with an interactive year slicer (2016, 2017, 2018).
* Total Revenue by Year: Compares annual revenue across 2016 (R$ 0.05M), 2017, and 2018.
* **Monthly Revenue (Sep 2016 – Sep 2018):** Chronologically sorted time-series line chart (2016-10 through 2018-08 on the visible axis) capturing real monthly fluctuations and seasonal peaks.
* Total Revenue by City: Horizontal bar chart ranking leading cities led by **São Paulo (R$ 2.7M), followed by Ibitinga (R$ 0.6M), Curitiba (R$ 0.5M), and Rio de Janeiro (R$ 0.4M)**.
* Total Revenue by Quarter: Quarterly column chart (2016-Q3 to 2018-Q3) tracking quarter-over-quarter revenue expansion.
* Total Revenue by State: Column chart highlighting state-level market concentration led by **SP (R$ 8.7M), followed by PR (R$ 1.3M), MG (R$ 1.0M), and RJ (R$ 0.8M)**.
* Total Revenue by Category: Treemap visualizing top revenue-generating product categories including health_beauty (R$ 1.26M), watches_gifts (R$ 1.20M), bed_bath_table (R$ 1.04M), sports_leisure (R$ 0.98M), and computers_accessories (R$ 0.90M).
* Total Revenue by Region: Donut chart showing Southeast accounting for **R$ 10.58M (78.36%) and South accounting for R$ 2.26M (16.74%)** out of R$ 13.50M.

---

## Key Quality & BI Improvements Completed

1. Chronological Time-Series Ordering: Configured proper date/year-month sorting on Monthly Revenue rather than sorting by metric value so actual peaks and dips are accurately reflected.
2. Accurate Currency Localization: Standardized monetary formatting from $ to Brazilian Real (R$) to match the native Olist dataset currency.
3. Clean Business Titles: Replaced raw schema column identifiers (by year_quarter) with clean business-friendly titles (Total Revenue by Quarter).
4. Gold Layer Order Reconciliation: Verified unique order count (98,205) using DISTINCTCOUNT(order_id) to prevent line-item fan-out inflation.

---

## Repository Structure

    ├── README.md
    ├── powerbi/
    │   └── README.md
    └── tests/
        └── test_sql_results.md

---

## Setup & Refresh Instructions

1. Firewall / Networking: Add your current public IP address under Networking in the Azure Synapse workspace (synapse-retail-mwd) before refreshing data.
2. Open Report: Launch the Power BI .pbix file in Power BI Desktop.
3. Authenticate & Refresh: Verify credentials for synapse-retail-mwd-ondemand.sql.azuresynapse.net / retail_dw and click Refresh in Import Mode.

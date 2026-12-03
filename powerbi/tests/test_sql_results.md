# QA & Reconciliation Check (Member 6B)

Checks comparing report figures and dimensional breakdowns against the Gold Star Schema (fact_sales, dim_product, dim_customer, dim_store, and dim_date) for the Olist dataset.

## Context & Notes
- Grain: Order-item level (order_id + order_item_id), excluding canceled orders.
- Model & Keys: Single-direction 1:* relationships from dimensions to fact_sales, keeping -1 (Unknown) dimension rows intact so no fact records are dropped.
- SQL / Gold Sync: Validated against the Gold layer figures (112,108 rows); ready to refresh or point to final SQL/Gold views once connection details and permissions are confirmed with Member 6A.

## KPI Check

| Metric | Gold Reference | Power BI / Check | Result |
|---|---|---|---|
| fact_sales rows | 112,108 | 112,108 | OK |
| Distinct orders (Total Orders) | 98,205 | 98,205 | OK |
| Total items sold (SUM(quantity)) | 112,108 | 112,108 | OK |
| Total revenue (SUM(sales_amount)) | 13,496,408.43 | 13,496,408.43 (13.50M) | OK |
| Net sales (SUM(net_sales)) | 13,496,408.43 | 13,496,408.43 | OK |
| Total freight (SUM(freight_value)) | 2,241,259.09 | 2,241,259.09 (2.24M) | OK |
| Average order value (AOV) | 137.43 | 137.43 | OK |

## Slice & Edge-Case Checks
- **Categories (dim_product):** Top revenue categories are health_beauty (1,255,695.13), watches_gifts (1,198,185.21), and bed_bath_table (1,035,964.06).
- **Locations (dim_store):** Highest revenue is in state SP (8,687,874.35) and city sao paulo (2,681,746.94).
- **Dates (dim_date):** Peak quarter is Q2 (4,136,649.04), and highest single month by month_name is May (1,496,030.94), with the monthly axis sorted chronologically (month ascending).
- **Unknown (-1) rows:** Retained in dimensions so unmapped keys never quietly drop sales or freight amounts.

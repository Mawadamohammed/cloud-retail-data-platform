# Business Insights

Source: Gold star schema in `03-curated` (Parquet), queried by `notebooks/06_business_insights.ipynb`. The notebook is read-only: it writes nothing to storage. Silver batch behind Gold: `batch_date = 2026-01-01`. Dataset: Olist Brazilian E-Commerce. The notebook was run on Synapse (Spark pool `sparkretail`) on 2026-11-30 and all five queries succeeded.

How to read the numbers:

- Revenue is `sum(sales_amount)`, the item price. Freight is shown separately (`docs/dimensional_model_documentation.md`, decision 2).
- Canceled orders are not in `fact_sales` (decision 3). There are no discounts in the data.
- A store is a seller (decision 1), so "store" results are seller results.
- Figures are copied from the notebook output of that run. Columns marked as calculated are derived from the shown columns and the Gold totals.

Gold check at the start of the run (notebook section 1): all three values MATCH the documented Gold run: 112,108 rows, `sum(sales_amount)` 13,496,408.43 and `sum(freight_value)` 2,241,259.09.

## 1. Monthly revenue trend

Question: how do revenue, orders and average order value change month by month?

Tables and columns: `fact_sales` (`date_key`, `order_id`, `sales_amount`, `freight_value`) joined to `dim_date` (`year`, `month`, `month_name`).

Result (copied from the notebook output, run on 2026-11-30; revenue and freight are the sums of `sales_amount` and `freight_value`):

| Year | Month | Orders | Items | Revenue | Freight | Avg order value |
|---:|---|---:|---:|---:|---:|---:|
| 2016 | September | 2 | 5 | 207.86 | 71.83 | 103.93 |
| 2016 | October | 296 | 349 | 46,514.99 | 6,980.02 | 157.15 |
| 2016 | December | 1 | 1 | 10.90 | 8.72 | 10.90 |
| 2017 | January | 787 | 953 | 120,098.27 | 16,845.19 | 152.60 |
| 2017 | February | 1,718 | 1,936 | 244,959.35 | 38,602.34 | 142.58 |
| 2017 | March | 2,617 | 2,975 | 368,341.32 | 57,276.64 | 140.75 |
| 2017 | April | 2,377 | 2,660 | 353,842.98 | 52,005.63 | 148.86 |
| 2017 | May | 3,640 | 4,106 | 503,159.19 | 79,551.64 | 138.23 |
| 2017 | June | 3,205 | 3,571 | 429,916.61 | 69,735.63 | 134.14 |
| 2017 | July | 3,946 | 4,493 | 492,287.30 | 86,466.43 | 124.76 |
| 2017 | August | 4,272 | 4,882 | 568,245.79 | 93,657.73 | 133.02 |
| 2017 | September | 4,227 | 4,815 | 621,415.91 | 95,686.81 | 147.01 |
| 2017 | October | 4,547 | 5,300 | 660,179.62 | 104,576.41 | 145.19 |
| 2017 | November | 7,421 | 8,626 | 1,003,862.14 | 168,329.54 | 135.27 |
| 2017 | December | 5,618 | 6,300 | 742,183.79 | 119,342.98 | 132.11 |
| 2018 | January | 7,187 | 8,173 | 945,456.29 | 156,463.72 | 131.55 |
| 2018 | February | 6,624 | 7,597 | 837,895.43 | 141,590.73 | 126.49 |
| 2018 | March | 7,168 | 8,195 | 981,051.06 | 171,605.93 | 136.87 |
| 2018 | April | 6,919 | 7,957 | 993,592.98 | 162,655.91 | 143.60 |
| 2018 | May | 6,833 | 7,898 | 992,871.75 | 152,814.71 | 145.31 |
| 2018 | June | 6,145 | 7,060 | 863,265.53 | 157,116.37 | 140.48 |
| 2018 | July | 6,233 | 7,039 | 878,044.27 | 161,739.31 | 140.87 |
| 2018 | August | 6,421 | 7,216 | 848,860.10 | 148,113.41 | 132.20 |
| 2018 | September | 1 | 1 | 145.00 | 21.46 | 145.00 |
| Total | | 98,205 | 112,108 | 13,496,408.43 | 2,241,259.09 | |

Checks: the items, revenue and freight columns add up exactly to the Gold totals from the sanity cell (112,108 items, 13,496,408.43 revenue, 2,241,259.09 freight). Each average order value equals revenue divided by orders, rounded to 2 decimals.

What it shows:

- Revenue and orders grow strongly from early 2017 to the peak in November 2017 (7,421 orders, 1,003,862.14 revenue), then stay between 742,183.79 (December 2017) and 993,592.98 (April 2018) a month through August 2018.
- September 2016, October 2016, December 2016 and September 2018 are edge months of the extract: 2, 296, 1 and 1 orders. They should not be read as trends.
- Average order value moves in a narrow band, 124.76 (July 2017) to 157.15 (October 2016); from March 2017 it stays between 124.76 and 148.86.
- Freight is about 16.6 percent of revenue over the whole period (2,241,259.09 of 13,496,408.43).

## 2. Top 10 product categories by revenue

Question: which categories bring the most revenue, and what share of the total?

Tables and columns: `fact_sales` (`product_key`, `sales_amount`) joined to `dim_product` (`category`).

Result (copied from the notebook output, run on 2026-11-30; `share_of_total_pct` is the category revenue divided by the total revenue of 13,496,408.43):

| Rank | Category | Items | Revenue | Share of total (%) |
|---:|---|---:|---:|---:|
| 1 | health_beauty | 9,634 | 1,255,695.13 | 9.30 |
| 2 | watches_gifts | 5,970 | 1,198,185.21 | 8.88 |
| 3 | bed_bath_table | 11,097 | 1,035,964.06 | 7.68 |
| 4 | sports_leisure | 8,590 | 979,740.92 | 7.26 |
| 5 | computers_accessories | 7,781 | 904,322.02 | 6.70 |
| 6 | furniture_decor | 8,298 | 727,465.05 | 5.39 |
| 7 | housewares | 6,915 | 626,825.80 | 4.64 |
| 8 | cool_stuff | 3,780 | 620,835.39 | 4.60 |
| 9 | auto | 4,205 | 586,620.73 | 4.35 |
| 10 | garden_tools | 4,328 | 481,009.94 | 3.56 |
| | Top 10 together | 70,598 | 8,416,664.25 | 62.36 |

Checks: every share equals revenue divided by 13,496,408.43, rounded to 2 decimals. The top 10 row is the sum of the ten rows above.

What it shows:

- The ten categories together bring 62.36 percent of revenue and 70,598 of the 112,108 items.
- health_beauty is first by revenue (1,255,695.13, 9.30 percent) and watches_gifts second (1,198,185.21, 8.88 percent).
- bed_bath_table sells the most items (11,097) but is third by revenue, so its revenue per item is lower than health_beauty or watches_gifts. watches_gifts has 5,970 items for the second highest revenue.
- Category names are shown as stored in Gold (English names from the translation table).

## 3. Revenue by customer state (top 10)

Question: where do customers spend the most?

Tables and columns: `fact_sales` (`customer_key`, `order_id`, `sales_amount`) joined to `dim_customer` (`customer_state`).

Result (copied from the notebook output, run on 2026-11-30; `customers` is the number of distinct customers, one per `customer_unique_id`; the last column is calculated from the revenue column and the total revenue of 13,496,408.43):

| Rank | State | Customers | Orders | Revenue | Revenue per customer | Share of total revenue (%) |
|---:|---|---:|---:|---:|---:|---:|
| 1 | SP | 39,744 | 41,133 | 5,167,080.60 | 130.01 | 38.28 |
| 2 | RJ | 12,239 | 12,699 | 1,811,784.13 | 148.03 | 13.42 |
| 3 | MG | 11,129 | 11,494 | 1,573,428.17 | 141.38 | 11.66 |
| 4 | RS | 5,233 | 5,416 | 742,889.68 | 141.96 | 5.50 |
| 5 | PR | 4,821 | 4,980 | 675,928.19 | 140.20 | 5.01 |
| 6 | SC | 3,498 | 3,600 | 518,276.28 | 148.16 | 3.84 |
| 7 | BA | 3,242 | 3,342 | 506,878.84 | 156.35 | 3.76 |
| 8 | DF | 2,054 | 2,117 | 300,085.75 | 146.10 | 2.22 |
| 9 | GO | 1,932 | 1,997 | 288,157.45 | 149.15 | 2.14 |
| 10 | ES | 1,950 | 2,019 | 273,622.03 | 140.32 | 2.03 |
| | Top 10 together | | 88,797 | 11,858,131.12 | | 87.86 |

Checks: every revenue per customer value equals revenue divided by customers, rounded to 2 decimals. Shares and the top 10 row are calculated from the table.

What it shows:

- Revenue is concentrated in a few states: SP alone brings 38.28 percent of revenue, and the top 3 states (SP, RJ, MG) bring 63.36 percent. The top 10 states bring 87.86 percent.
- SP has the largest number of customers (39,744) and the lowest revenue per customer in the top 10 (130.01). BA has the highest (156.35).
- Orders per customer are close to 1 in every state shown (between 1.03 and 1.04), so customers mostly appear with a single order in this data.

## 4. Top 10 sellers by revenue

Question: how concentrated is revenue among sellers?

Tables and columns: `fact_sales` (`store_key`, `order_id`, `sales_amount`) joined to `dim_store` (`seller_id`, `store_city`, `store_state`). Sellers are shown by `seller_id` in the notebook; the ids are not listed here.

Result (copied from the notebook output, run on 2026-11-30; sellers are identified by `seller_id`, which the notebook table shows only in part, so the ids are not listed here; city and state come from `dim_store`; the revenue per order column is calculated from the revenue and orders columns):

| Rank | Seller city | State | Orders | Revenue | Share of total (%) | Revenue per order |
|---:|---|---|---:|---:|---:|---:|
| 1 | guariba | SP | 1,131 | 229,237.63 | 1.70 | 202.69 |
| 2 | lauro de freitas | BA | 358 | 222,776.05 | 1.65 | 622.28 |
| 3 | ibitinga | SP | 1,804 | 200,326.12 | 1.48 | 111.05 |
| 4 | sumare | SP | 584 | 192,842.13 | 1.43 | 330.21 |
| 5 | itaquaquecetuba | SP | 982 | 187,923.89 | 1.39 | 191.37 |
| 6 | barueri | SP | 332 | 172,583.88 | 1.28 | 519.83 |
| 7 | piracicaba | SP | 1,314 | 160,236.57 | 1.19 | 121.95 |
| 8 | sao paulo | SP | 1,159 | 141,715.54 | 1.05 | 122.27 |
| 9 | sao paulo | SP | 915 | 138,968.55 | 1.03 | 151.88 |
| 10 | sao paulo | SP | 1,286 | 135,159.70 | 1.00 | 105.10 |
| | Top 10 together | | 9,865 | 1,781,770.06 | 13.20 | |

Checks: every share equals revenue divided by 13,496,408.43, rounded to 2 decimals. The top 10 row is the sum of the ten rows above.

What it shows:

- Revenue is not concentrated in a single seller: the largest seller brings 1.70 percent of total revenue and the top 10 sellers together bring 13.20 percent.
- Nine of the ten sellers are in SP. The one outside SP is in BA (lauro de freitas, rank 2).
- Revenue per order differs widely between top sellers, from 105.10 (rank 10) to 622.28 (rank 2), so a high revenue rank comes from different order volumes and order values.
- Three of the ten rows have the city "sao paulo". They are three different sellers (different `seller_id`).

## 5. Order status mix and freight share

Question: how are items split by order status, and how large is freight compared with revenue?

Tables and columns: `fact_sales` (`order_status`, `sales_amount`, `freight_value`).

Result (copied from the notebook output, run on 2026-11-30). The notebook displayed the revenue of `delivered` in scientific notation (1.322149811E7); the exact value 13,221,498.11 is calculated as the total revenue 13,496,408.43 minus the revenue of the other five statuses. It equals the displayed rounded value, and the freight percentage for `delivered` (16.63) matches it. Shares are calculated from the table.

| Order status | Items | Share of items (%) | Revenue | Share of revenue (%) | Freight | Freight as % of revenue |
|---|---:|---:|---:|---:|---:|---:|
| delivered | 110,197 | 98.30 | 13,221,498.11 | 97.96 | 2,198,275.64 | 16.63 |
| shipped | 1,185 | 1.06 | 150,727.44 | 1.12 | 26,401.90 | 17.52 |
| invoiced | 359 | 0.32 | 61,526.37 | 0.46 | 7,462.38 | 12.13 |
| processing | 357 | 0.32 | 60,439.22 | 0.45 | 8,954.89 | 14.82 |
| unavailable | 7 | 0.01 | 2,007.69 | 0.01 | 132.80 | 6.61 |
| approved | 3 | 0.00 | 209.60 | less than 0.01 | 31.48 | 15.02 |
| Total | 112,108 | 100.00 | 13,496,408.43 | 100.00 | 2,241,259.09 | 16.61 |

Checks: the items add up to 112,108 and the freight to 2,241,259.09, equal to the Gold totals. The freight percentage of every status equals freight divided by revenue, rounded to 2 decimals. The total freight percentage is calculated from the two totals.

What it shows:

- Almost all items are `delivered`: 98.30 percent of items and 97.96 percent of revenue.
- The other five statuses together are 1,911 items (1.70 percent) and 274,910.32 of revenue. Canceled orders do not appear because they are excluded from the fact table.
- Freight is 16.61 percent of revenue overall. Among the statuses, it ranges from 6.61 percent (`unavailable`, 7 items) to 17.52 percent (`shipped`); `delivered` is 16.63 percent.

## Limits

- Results describe one historical Olist extract. They are not a forecast.
- Orders without items (775 in Silver) are not in the fact table by construction.
- Only the five Gold tables are used. `order_payments`, `geolocation` and `order_reviews` are not part of these insights.
- The model decisions (store = seller, net sales = price, canceled orders excluded) are listed in `docs/dimensional_model_documentation.md` as needing team sign-off.
- The results were not compared with any source outside Gold and Silver.

## Cost of this analysis

The notebook reads Gold only and runs five aggregations over 112,108 fact rows on the existing `sparkretail` pool (Small, auto-pause after 5 idle minutes). The cost comes from the session time. The extra cost of this notebook alone was not measured, because other Spark sessions ran in the same period and Cost analysis updates with a delay. The resource group total for November was 7.21 USD at 17:36 on 2026-11-30 and 10.98 USD on 2026-12-01 (see `docs/cost_report.md` section 1). That rise covers all sessions between the two readings and cannot be assigned to this notebook. The budget limit is 20 USD.

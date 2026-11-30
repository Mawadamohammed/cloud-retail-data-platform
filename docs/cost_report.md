# Cost Report

Scope: Azure cost of the Cloud Retail Data Platform (resource group `rg-retail-data-platform`, Poland Central) on an Azure for Students subscription, and the controls that keep it low. Figures are read from Azure Cost Management > Cost analysis on the dates shown; they are snapshots, not live values.

## 1. Spend so far

| Snapshot | Total (USD) | Detail |
|---|---|---|
| 2026-11-30, morning | about 7.19 | Synapse about 7.16, storage a few cents. Forecast 7.20, close to the total. |
| 2026-11-30, about 17:36 (Cairo time) | 7.49 | Subscription view, month Nov 2026. Synapse 7.46, storage 0.03, bandwidth 0.00. Resource group `rg-retail-data-platform` 7.21, location Poland Central 7.48. |

Notes:

- The morning snapshot is from before the Gold production run (notebooks 04 and 05 writing to `03-curated`) and does not include it. The Gold run uses the same Small pool; the execution timestamps in the notebook 04 output start at about 14:01 UTC (16:01 Cairo time) on 2026-11-30. Whether the 17:36 snapshot already includes the Gold run is not confirmed, because Cost analysis lags by several hours.
- The 7.49 total is for the whole subscription, so it is higher than the 7.21 shown for the project resource group; the difference is small amounts in other resource groups.
  
## 2. What costs money

| Resource | Billing driver | Observed |
|---|---|---|
| Synapse Spark pool `sparkretail` (Small) | Time the pool is running, per vCore-hour | Almost all of the spend |
| ADLS Gen2 storage `stretaildatalake01` | GB stored and operations | A few cents; 451,535 Silver rows across 7 entities, stored as Parquet |
| Managed identity, role assignments | No charge | None |
| GitHub Actions (`ci.yml`) | Free for standard runners in public repositories | None; see https://docs.github.com/en/actions/concepts/billing-and-usage |

Not yet measured: serverless SQL queries over `03-curated` and Power BI refreshes, if the team adds them.

## 3. Cost controls in place

| Control | Effect |
|---|---|
| Pool auto-pause after 5 idle minutes | An idle pool stops billing |
| Small node size, one entity per notebook run | Short sessions, no large cluster |
| Stop the notebook session after use | Lets the pool pause sooner than waiting for auto-pause |
| Isolated first Gold run (`06-tmp/gold_smoke_test`) before the production write | A mistake is caught on a throwaway path, not rebuilt in `03-curated` |
| Parquet with `batch_date` partitions | Re-runs overwrite one partition; reads touch only the needed batch |
| Budget `retail-budget` on resource group `rg-retail-data-platform`: 20 USD, monthly reset, alerts on actual cost at 50 percent (10 USD), 80 percent (16 USD) and 100 percent (20 USD), email only, created 2026-11-30 | Notifies the owner; it does not stop resources |
| Read-only CI on a public repository | No cost |

Limit: the budget alert is a notification, not a cap, and there is no action group, so nothing stops automatically. It covers the project resource group only; the subscription has no budget. The budget was created on 2026-11-30, so the spend before that date was controlled only by stopping sessions and checking Cost analysis.

## 4. How to refresh this report

1. Azure portal > Cost Management > Cost analysis, scope: resource group `rg-retail-data-platform`.
2. Set the date range to the whole project and group by Service name.
3. Add a row to the table in section 1 with the date, the total and the Synapse and storage amounts.
4. Check again after every Spark session, and wait a few hours before treating a figure as final.

## 5. Recommendations

- Before submission, read Cost analysis again and update section 1 so it includes the Gold run.
- When the project is finished, delete the Spark pool (and the workspace if it is not needed) and keep only what must stay; storage alone costs cents.
- If an orchestration pipeline is added later (the plan lists it as a later phase), measure its cost on a first run before scheduling it.


# ADR 0006: Small Synapse Spark pool with auto-pause and a budget alert

Date: 2026-11-30
Status: Implemented

## Context

The project runs on an Azure for Students subscription with limited credit. The dataset is small (about 450,000 Silver rows across 7 entities). Spark pools bill for the time they run, not for the data stored.

## Decision

- One Synapse Spark pool, `sparkretail`, node size Small, auto-pause after 5 idle minutes.
- Notebooks run one entity per run, so each session is short.
- A first Gold build writes to an isolated path (`06-tmp/gold_smoke_test`) and is reconciled before the production write to `03-curated`.
- A monthly budget, `retail-budget`, on resource group `rg-retail-data-platform` (20 USD) emails the owner at 50, 80 and 100 percent of actual cost. It was created on 2026-11-30, after the first Spark sessions had run. It has no action group and does not stop resources.
- After each session the notebook session is stopped, and Cost analysis is checked.

## Consequences

- A pool that is left idle pauses itself after 5 minutes, so a forgotten session stops billing soon after the last cell finishes.
- A budget alert only notifies. Spend is controlled by the habits above, not by the alert.
- A larger pool would be faster but is not needed at this data size.
- Measured spend is in `docs/cost_report.md`.

## Evidence

- `README.md` (Compute, Security and cost), `docs/security.md` section 3.
- `docs/cost_report.md`.

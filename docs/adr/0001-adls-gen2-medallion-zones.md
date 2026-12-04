# ADR 0001: ADLS Gen2 data lake with zoned layers

Date: 2026-11-30
Status: Implemented

## Context

The project turns 9 Olist CSV files into data that analysts can query. We need to keep the raw files untouched, keep cleaned data separate, and keep records of rejected rows and run results. The storage must work with Synapse Spark and be cheap on an Azure for Students subscription.

## Decision

One ADLS Gen2 account (`stretaildatalake01`, hierarchical namespace on, resource group `rg-retail-data-platform`, Poland Central) with one container, `retail-data`, split into numbered zones:

| Zone | Content |
|---|---|
| `01-raw` | Bronze: CSV files exactly as received |
| `02-processed` | Silver: typed, deduplicated Parquet |
| `03-curated` | Gold: star schema (fact and dimension tables) |
| `04-quarantine` | Rejected rows with a `rejection_reason` |
| `05-audit` | Profiling, reconciliation and data-quality results |

Within a zone, data is grouped as `<group>/<entity>/` (for example `02-processed/sales/orders/`).

## Consequences

- Each layer has one purpose and one owner, so a problem can be traced to the layer where it started.
- Bronze is read-only (no notebook writes to `01-raw`), so any batch can be re-run from the original files.
- The hierarchical namespace gives real folders, which the abfss paths in the notebooks rely on.
- Reading across zones needs the full abfss path; the account and container names are set once in the Parameters cell of each notebook.

## Evidence

- `docs/data/silver_data_contract_en.md`, section 2 (layer locations) and guarantee G1.
- `README.md`, Architecture section; `docs/architecture_diagram.png`.
- Gold written to `03-curated` by `notebooks/04_silver_to_gold.ipynb`.

## Amendment 2026-12-04

The architecture diagram moved: the README Architecture section now shows `assets/architecture_3d.svg`, and the older `docs/architecture_diagram.png` was removed from the repository. The decision and the rest of the evidence above are unchanged.


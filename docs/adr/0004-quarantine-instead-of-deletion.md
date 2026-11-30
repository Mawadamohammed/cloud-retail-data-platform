# ADR 0004: Rejected rows go to quarantine, not deletion

Date: 2026-11-30
Status: Implemented

## Context

Source rows can be invalid (missing required values, wrong types, duplicate business keys). Dropping them silently would hide data problems and make row counts impossible to explain.

## Decision

Every Bronze row ends in exactly one place, Silver or `04-quarantine` (`Input = Valid + Rejected`). A rejected row keeps its original values and gets a `rejection_reason` code; several reasons for one row are joined with `;`. Deduplication runs on valid rows only, ordered by `_row_id`, and the first occurrence is kept; later ones are quarantined as `DUPLICATE_BUSINESS_KEY`. Warn-only rules (for example 9 zero-value payments) never reject a row; they are reported.

## Consequences

- Reconciliation is a hard check: the notebook asserts the equation and the run fails if it does not hold (guarantee G2).
- A data owner can investigate and fix the source from the quarantine data (guarantee G6).
- An entity with no rejected rows has no Parquet files in quarantine. That is normal and is documented in the README.
- Latest full run (2026-11-29, batch `2026-01-01`): rejected = 0 for all 7 active entities, one WARN.

## Evidence

- `docs/data/silver_data_contract_en.md`, sections 7.2, 9 and 11 (G2, G6).
- `docs/run_results/README.md` and the screenshots in `docs/run_results/`.


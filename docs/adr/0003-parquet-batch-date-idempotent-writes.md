# ADR 0003: Parquet with a batch_date partition and dynamic partition overwrite

Date: 2026-11-30
Status: Implemented

## Context

The same batch may be run more than once (a fix, a retry, a review). Re-running must not duplicate rows, and consumers must never mix two batches by accident. Source files are CSV with no types.

## Decision

- Silver, quarantine, audit and Gold outputs are Parquet.
- Silver and quarantine are partitioned by `batch_date` (format `YYYY-MM-DD`, set in the Parameters cell). The partition column has no leading underscore, because Spark hides directories that start with one.
- Writes use `partitionOverwriteMode = dynamic`, so a re-run replaces only the partition of that batch.
- Consumers always filter on one `batch_date`.
- Gold tables are rewritten with overwrite mode, with deterministic keys (ADR 0005), so a re-run gives the same result.

## Consequences

- Re-running a batch is safe: Silver contract guarantee G3 (idempotency) and G4 (determinism).
- Parquet keeps types and compresses, so storage stays small and Spark reads only the needed columns.
- A reader that forgets the `batch_date` filter would mix batches; the contract states the rule (section 11.2) and it is not enforced by the storage layer.
- Append-only writes were not used because every re-run would duplicate rows.

## Evidence

- `docs/data/silver_data_contract_en.md`, sections 2, 3 and 11 (G3, G4, G11) and 11.2.
- `notebooks/02_bronze_to_silver.ipynb`, `notebooks/04_silver_to_gold.ipynb` (write calls).


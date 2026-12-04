# Architecture Decision Records

Each record explains one design decision of the Cloud Retail Data Platform: the context, the choice, what it costs us and where the evidence is in this repository. Records describe what is implemented. They are dated and are not rewritten; a changed decision gets a new record that supersedes the old one.

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-adls-gen2-medallion-zones.md) | ADLS Gen2 data lake with Bronze, Silver, Gold, quarantine and audit zones | Implemented |
| [0002](0002-managed-identity-no-secrets.md) | Synapse Managed Identity for storage access, no keys or SAS tokens in code | Implemented |
| [0003](0003-parquet-batch-date-idempotent-writes.md) | Parquet with a `batch_date` partition and dynamic partition overwrite | Implemented |
| [0004](0004-quarantine-instead-of-deletion.md) | Rejected rows go to quarantine with a reason code, never deleted | Implemented |
| [0005](0005-star-schema-order-item-grain.md) | Star schema at order-item grain with surrogate keys and an Unknown member | Implemented |
| [0006](0006-small-spark-pool-auto-pause.md) | Small Synapse Spark pool with auto-pause and a budget alert | Implemented |
| [0007](0007-read-only-ci-checks.md) | Read-only GitHub Actions checks | Implemented |
| [0008](0008-synapse-pipeline-orchestration.md) | Synapse pipeline for end-to-end orchestration, manual trigger | Implemented |
| [0009](0009-delta-lake-zorder-demo.md) | Delta Lake and Z-ordering shown on a copy, production Gold stays Parquet | Implemented |
| [0010](0010-dedicated-sql-pool-warehouse.md) | Physical warehouse load on a small dedicated SQL pool, kept paused | Implemented |

Template: Status, Context, Decision, Consequences, Evidence.


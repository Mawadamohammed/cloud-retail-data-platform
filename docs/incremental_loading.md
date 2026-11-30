# Incremental loading

Status: this page describes what the pipeline does today and a design for later. Incremental loading is not implemented. Only one batch (`2026-01-01`) has been processed, and the source is a fixed set of 9 CSV files, so there is no second batch to load.

## 1. What the pipeline does today

| Stage | Notebook | Behavior |
|---|---|---|
| Bronze | none (files in `01-raw/<group>/`) | One CSV per entity. No batch folder, so each run of notebook 02 reads the whole file again. |
| Silver and Quarantine | `02_bronze_to_silver` | Written with `partitionBy("batch_date")` and dynamic partition overwrite. A rerun of the same `BATCH_DATE` replaces only that partition. Other batches are not touched. |
| Audit | `02`, `03` | Reconciliation, quality results and ingestion validation are stored per entity and `batch_date` and overwritten on rerun. |
| Quality checks | `03_data_quality` | Reads one `BATCH_DATE` from Silver and Quarantine. |
| Gold | `04_silver_to_gold` | Reads one `BATCH_DATE` from Silver and overwrites every Gold table in `03-curated`. Gold is a snapshot of one batch, not an accumulation of batches. |
| Checks on Gold | `05`, `06`, `07` | Filter on one `BATCH_DATE` (notebook 06 reads Gold only). |

Result: reruns are safe (idempotent per batch), and batches are kept apart in Silver, Quarantine and the audit folders.

## 2. What is not incremental yet

- There is no new data to load. The 9 source files are static.
- Notebook 02 does not check whether a batch was already processed. It always processes the batch it is given.
- Deduplication on the business key happens inside one batch only, not across batches.
- Gold reads one batch and replaces its tables. It does not merge batches.

## 3. Design for a real incremental load (not implemented)

1. Land each new extract in its own Bronze folder, for example `01-raw/<group>/batch_date=<YYYY-MM-DD>/`. This needs a team decision because the current paths have no batch folder.
2. Before processing a batch, notebook 02 reads the reconciliation record for that entity and `batch_date`. If it exists and `reconciled` is true, the batch is skipped, unless a rerun is forced.
3. Silver keeps one partition per batch. Rerunning a batch replaces only its partition, as today.
4. Decide how a key that appears in two batches is treated (latest wins, or first wins). Today this is undefined because deduplication is per batch.
5. Gold reads the latest batch, or all batches with a merge on the business key. This changes `04_silver_to_gold` and needs the Gold owner.
6. Notebook 07 already reports one batch at a time, so it works for any batch key without changes.

## 4. Risks to check before building it

- Changing `BATCH_DATE` in notebook 04 overwrites the verified Gold tables with the new snapshot.
- Reprocessing the same source file under a second `BATCH_DATE` would create duplicate business keys across Silver partitions. Any reader that does not filter on `batch_date` would double count.
- Each run of notebooks 02 and 03 uses the Spark pool and adds to the Azure cost.

## 5. Open decisions

- Bronze layout per batch (section 3, step 1).
- Which record wins when a key repeats across batches (section 3, step 4).
- Whether Gold stays a one-batch snapshot or becomes cumulative (section 3, step 5).

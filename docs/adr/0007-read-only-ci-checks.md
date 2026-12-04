# ADR 0007: Read-only GitHub Actions checks

Date: 2026-11-30
Status: Implemented

## Context

The repository is public and several people edit notebooks and documents through the GitHub web interface. Typical mistakes are an invalid notebook file, a secret pasted into a file, or a README link to a file that does not exist.

## Decision

A workflow, `.github/workflows/ci.yml`, runs on every pull request and every push to `main`. It has read-only permissions (`contents: read`), uses no secrets and no Azure credentials, and deploys nothing. Its only action is `actions/checkout`, pinned to a full commit SHA. Three checks, written in plain Python with no installed packages:

1. Every `notebooks/*.ipynb` is valid JSON with a notebook structure.
2. No secret patterns (keys, SAS signatures, tokens, private keys) in tracked text files; the report shows file and line, never the value.
3. Every relative link and anchor in `README.md` exists.

## Consequences

- Mistakes are caught before they reach readers, at no cost: standard GitHub-hosted runners are free for public repositories (https://docs.github.com/en/actions/concepts/billing-and-usage). If the repository became private, usage would count against the plan's included minutes.
- The workflow cannot deploy or change anything, so it cannot be used to damage the Azure setup.
- The checks do not run the notebooks and do not test data quality; that happens in Synapse (notebooks 03 and 05).

## Evidence

- `.github/workflows/ci.yml`.

## Amendment 2026-12-04

The workflow now runs four checks, not three: "the ingestion script compiles and no notebook or script holds a machine-specific path" was added after this record was written. The decision (read-only, no secrets, no deployment) is unchanged.

# ADR 0002: Managed Identity for storage access, no secrets in code

Date: 2026-11-30
Status: Implemented

## Context

The notebooks read and write the data lake. Account keys and SAS tokens would have to be stored somewhere, shared between team members and rotated. This repository is public.

## Decision

The Synapse workspace managed identity (`synapse-retail-mwd`) holds the role Storage Blob Data Contributor on the storage account. Notebooks use abfss paths and need no credential. No account key, SAS token or connection string is stored in notebooks or in the repository. The local ingestion validation script reads credentials from environment variables or uses an Azure login.

## Consequences

- No secret exists in the code, so none can leak through the public repository (Silver contract guarantee G9).
- Access is granted and removed through role assignments, not by sharing strings.
- Known limitations, recorded in `docs/security.md`: storage account key access is still enabled, public network access is enabled from all networks, and team members hold broad Contributor roles. Recommended hardening (disable key access, private endpoints, least-privilege roles) is listed there and is not done.
- A repository check (`.github/workflows/ci.yml`) scans for secret patterns on every push and pull request (see ADR 0007).

## Evidence

- `docs/security.md`, sections 1, 2 and 4 (settings verified in the Azure portal on 2026-11-29).
- `docs/data/silver_data_contract_en.md`, section 2 and guarantee G9.

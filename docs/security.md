# Security Overview

Scope: Azure resources of the Cloud Retail Data Platform (resource group `rg-retail-data-platform`, storage account `stretaildatalake01`, Synapse workspace `synapse-retail-mwd`). Settings below were verified in the Azure portal on 2026-11-29, except the budget in section 3, which was created on 2026-11-30.

## 1. Identity and access

Access follows two layers: management-plane roles (who can manage the resources) and data-plane roles (who can read and write data).

| Role | Assigned to | Scope | Purpose |
|---|---|---|---|
| Owner | 1 user (project owner) | Subscription | Full control of the subscription |
| Contributor | 5 team members | Resource group (inherited) | Manage resources |
| Storage Blob Data Contributor | 6 team members | Resource group (inherited) or this resource | Read and write data in the lake |
| Storage Blob Data Contributor | Managed identity of `synapse-retail-mwd` | Storage account | Lets Spark notebooks read and write ADLS Gen2 without credentials |
| User Access Administrator | 1 university administrator | Root (inherited) | Managed by the institution |

Notebooks access the lake through ABFSS with the workspace Managed Identity. No account keys or SAS tokens are stored in the notebooks.

## 2. Storage account configuration

| Setting | Value |
|---|---|
| Account kind | StorageV2 (hierarchical namespace enabled, ADLS Gen2) |
| Secure transfer required | Enabled (HTTPS only) |
| Minimum TLS version | 1.2 |
| Blob anonymous access | Disabled |
| Storage account key access | Enabled |
| Public network access | Enabled from all networks |
| Private endpoints | None |
| Network security perimeter | None associated |

## 3. Cost and abuse protection

A monthly budget (`retail-budget`, 20 USD, resource group scope) emails the owner when actual cost reaches 50, 80 and 100 percent of the limit. It was created on 2026-11-30. It sends notifications only, has no action group and does not stop resources.

## 4. Known limitations and recommended hardening

This project runs on an Azure for Students subscription, so the current setup favors team access and low cost. For a production deployment we recommend:

1. Disable storage account key access and rely on Microsoft Entra ID authorization only.
2. Restrict public network access to selected networks, or use private endpoints for storage and Synapse.
3. Apply least privilege: replace broad Contributor roles with narrower roles per member.
4. Review role assignments regularly and remove access when a member leaves the project.
5. Enable Microsoft Defender for Cloud for the storage account.

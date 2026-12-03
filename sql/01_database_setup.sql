/* =====================================================================
   File          : sql/01_database_setup.sql
   Purpose       : Create the serverless SQL database, the security objects and the schemas.
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw (created in STEP 1 while connected to master)
   Run order     : step 1 of 5 (01, 02, 03, 04, 05)
   Prerequisites : Synapse workspace synapse-retail-mwd and the Gold layer in ADLS Gen2.
   Re-runnable   : yes (idempotent)
   Notes         :
     * Run in Synapse Studio > Develop > SQL script, pool "Built-in".
     * The master-key password is generated at run time (NEWID), so there is nothing
       to type and no secret in this file (team rule and CI secret scan).
   ===================================================================== */

/* ---------- STEP 1 : run while "Use database" = master ---------- */
-- BIN2_UTF8 collation = best performance for Parquet string columns + correct Unicode (city names).
IF DB_ID('retail_dw') IS NULL
    CREATE DATABASE retail_dw COLLATE Latin1_General_100_BIN2_UTF8;
GO

/* ---------- STEP 2 : switch "Use database" dropdown to retail_dw, then run the rest ---------- */

-- Master key: required before creating a database scoped credential.
IF NOT EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
BEGIN
    DECLARE @pwd nvarchar(128) = CONCAT(CONVERT(nvarchar(36), NEWID()), N'-Aa1!');
    DECLARE @sql nvarchar(400) = N'CREATE MASTER KEY ENCRYPTION BY PASSWORD = ' + QUOTENAME(@pwd, '''');
    EXEC (@sql);
END
GO

-- Credential = Managed Identity of workspace synapse-retail-mwd (ADR 0002: no secrets).
-- It already holds Storage Blob Data Contributor on stretaildatalake01 (docs/security.md).
IF NOT EXISTS (SELECT 1 FROM sys.database_scoped_credentials WHERE name = 'cred_workspace_identity')
    CREATE DATABASE SCOPED CREDENTIAL cred_workspace_identity
    WITH IDENTITY = 'Managed Identity';
GO

-- Schemas
--   ext : external tables  (1:1 with the Gold Parquet folders - not for end users)
--   bi  : clean views      (what Power BI and analysts query)
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ext') EXEC('CREATE SCHEMA ext');
GO
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'bi')  EXEC('CREATE SCHEMA bi');
GO

/* ---------- OPTIONAL : give Power BI / analysts read access (fill in the real user) ----------
-- CREATE USER [analyst@yourdomain.com] FROM EXTERNAL PROVIDER;
-- GRANT SELECT ON SCHEMA::bi TO [analyst@yourdomain.com];
-- GRANT REFERENCES ON DATABASE SCOPED CREDENTIAL::cred_workspace_identity TO [analyst@yourdomain.com];
-----------------------------------------------------------------------------------------------*/

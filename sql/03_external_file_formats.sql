/* =====================================================================
   File          : sql/03_external_file_formats.sql
   Purpose       : Define the Parquet file format used by every external table.
   Author        : salmatork (Member 6, task 6A, serverless SQL / data serving)
   Target        : Azure Synapse Analytics serverless SQL pool (Built-in)
   Database      : retail_dw
   Run order     : step 3 of 5 (01, 02, 03, 04, 05)
   Prerequisites : 01_database_setup.sql has been run.
   Re-runnable   : yes (creates the file format only if it does not exist)
   ===================================================================== */

-- Spark writes Parquet with Snappy compression by default.
IF NOT EXISTS (SELECT 1 FROM sys.external_file_formats WHERE name = 'ff_parquet_snappy')
    CREATE EXTERNAL FILE FORMAT ff_parquet_snappy
    WITH (
        FORMAT_TYPE      = PARQUET,
        DATA_COMPRESSION = 'org.apache.hadoop.io.compress.SnappyCodec'
    );
GO

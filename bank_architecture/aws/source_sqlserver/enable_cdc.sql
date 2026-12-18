-- Execute only on a dedicated source test database, not the banking source.
-- Table TRADE_EVENT must exist and DBA must approve enabling CDC.
EXEC sys.sp_cdc_enable_db;
EXEC sys.sp_cdc_enable_table @source_schema=N'dbo', @source_name=N'TRADE_EVENT', @role_name=NULL, @supports_net_changes=0;
SELECT name,is_cdc_enabled FROM sys.databases WHERE database_id=DB_ID();
EXEC sys.sp_cdc_help_change_data_capture;

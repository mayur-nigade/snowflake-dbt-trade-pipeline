--  /  QA-27  /  Archival killed between steps  /  Cancel after the cold merge, before the hot delete  /  Rerun completes; no duplicate in cold; counts match  / 
SELECT * FROM OPS.MONITOR.ARCHIVE_VERIFY WHERE batch_rows<>cold_rows_ok;

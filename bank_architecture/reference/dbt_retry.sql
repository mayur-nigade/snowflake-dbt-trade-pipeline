EXECUTE DBT PROJECT OPS.DBT.BANK_DP
  ARGS = 'build --select "result:error+ result:skipped+ 1+result:fail" --state ./imports/state/target --target prod --vars ''{"run_group": "daily"}'''
  DBT_VERSION = '1.9.4'
  IMPORTS = (SYSTEM$LOCATE_DBT_ARTIFACTS('<failed_query_id>') AS 'state');
CALL OPS.DBT.SP_PUBLISH('daily');      -- publishes when the latest result of every node is green

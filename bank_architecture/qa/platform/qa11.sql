--  /  QA-11  /  Composite-key entity  /  Commission allocation by `ALLOCATION_ID, FEE_TYPE_CODE` with updates and deletes  /  Correct rows; generated predicates use both columns  / 
SELECT allocation_id,fee_type_code,count(*) FROM SILVER.REVENUE.COMMISSION_ALLOCATION_HOT GROUP BY 1,2 HAVING count(*)>1;

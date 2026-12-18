--  /  QA-19  /  Fee type corrected  /  Change `fee_type_code` of a commission  /  Old `commission_key` row gone, new one present  / 
SELECT commission_id,fee_type_code,count(*) FROM GOLD.REVENUE.FCT_COMMISSION_REVENUE GROUP BY 1,2 HAVING count(*)>1;

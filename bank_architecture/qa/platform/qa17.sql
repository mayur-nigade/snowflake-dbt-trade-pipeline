--  /  QA-17  /  Readership partial date  /  Change one hit on a date with 1,000 hits  /  Date still has 1,000 rows (999 unchanged)  / 
SELECT read_date,count(*) FROM GOLD.RESEARCH.FCT_RESEARCH_READERSHIP GROUP BY 1;

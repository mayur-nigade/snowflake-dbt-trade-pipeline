--  /  QA-18  /  Date emptied  /  Delete every hit of one date  /  Fact and aggregates have no rows for that date  / 
SELECT a.* FROM GOLD.RESEARCH.AGG_READERSHIP_REPORT_DAILY a WHERE NOT EXISTS(SELECT 1 FROM GOLD.RESEARCH.FCT_RESEARCH_READERSHIP f WHERE f.read_date=a.read_date);

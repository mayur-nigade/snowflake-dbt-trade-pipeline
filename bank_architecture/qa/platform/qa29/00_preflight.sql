-- Run only once on the dedicated bank_dp lab. Abort if T1/T2/T3/T4/T9 exist.
EXECUTE IMMEDIATE $$ DECLARE n NUMBER; occupied EXCEPTION(-20101,'QA keys already present; use fresh lab'); BEGIN
 SELECT COUNT(*) INTO :n FROM RAW.TRADES.TRADE_EVENT WHERE trade_event_id IN ('T1','T2','T3','T4','T9'); IF (n>0) THEN RAISE occupied;END IF;
END; $$;
SELECT * FROM OPS.CONTROL.ARCHIVE_WATERMARK WHERE wm_group='TRADES';

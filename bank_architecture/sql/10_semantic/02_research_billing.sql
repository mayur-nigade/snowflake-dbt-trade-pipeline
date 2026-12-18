CREATE OR REPLACE SEMANTIC VIEW SEMANTIC.SELF_SERVICE.SV_RESEARCH_BILLING
  TABLES (
    reads  AS GOLD.RESEARCH.FCT_RESEARCH_READERSHIP PRIMARY KEY (hit_id)
           WITH SYNONYMS = ('readership', 'hits') COMMENT = 'One row per read hit; scanner hits excluded',
    client AS GOLD.CONFORMED.DIM_CLIENT_CURRENT PRIMARY KEY (client_key),
    dt     AS GOLD.CONFORMED.DIM_DATE PRIMARY KEY (calendar_date)
  )
  RELATIONSHIPS (
    reads_client AS reads (client_key) REFERENCES client,
    reads_date   AS reads (read_date) REFERENCES dt
  )
  FACTS ( reads.billable_flag AS IFF(is_billable, 1, 0) )
  DIMENSIONS (
    reads.channel AS channel WITH SYNONYMS = ('platform', 'read channel'),
    client.client_name AS client_legal_name WITH SYNONYMS = ('client', 'customer'),
    dt.fiscal_year AS fiscal_year COMMENT = 'Fiscal year runs December to November',
    dt.fiscal_quarter AS fiscal_quarter COMMENT = 'Fiscal quarter label, for example FY2026-Q4'
  )
  METRICS (
    reads.total_reads AS COUNT(reads.hit_id),
    reads.billable_reads AS SUM(reads.billable_flag) WITH SYNONYMS = ('chargeable reads')
  )
  COMMENT = 'Research readership and MiFID II billing (UAT)'
  AI_SQL_GENERATION 'Use fiscal_year and fiscal_quarter for years and quarters; the fiscal year runs December to November. "Last fiscal quarter" means the last complete fiscal quarter before today.'
  AI_QUESTION_CATEGORIZATION 'Decline questions about trades, commissions or contact details.'
  AI_VERIFIED_QUERIES (
    reads_by_channel_last_fiscal_quarter AS (
      QUESTION 'Billable reads by channel last fiscal quarter'
      ONBOARDING_QUESTION TRUE
      SQL 'WITH q AS (
             SELECT MAX(fiscal_quarter) AS fq FROM __dt
             WHERE calendar_date < (SELECT MIN(calendar_date) FROM __dt
                                    WHERE fiscal_quarter = (SELECT fiscal_quarter FROM __dt WHERE calendar_date = CURRENT_DATE)))
           SELECT r.channel, SUM(r.billable_flag) AS billable_reads
           FROM __reads r JOIN __dt d ON d.calendar_date = r.read_date
           WHERE d.fiscal_quarter = (SELECT fq FROM q)
           GROUP BY r.channel ORDER BY billable_reads DESC'
    )
  );

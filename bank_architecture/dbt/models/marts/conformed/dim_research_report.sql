select report_id,report_name,analyst_id from {{ ref('stg_readership__report') }}

-- int_client__fact_keys_seen (ephemeral, tag conformed_keys): every golden id any fact can reference
select distinct golden_client_id from {{ ref('int_client__xref') }}

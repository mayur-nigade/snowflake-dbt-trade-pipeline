select contact_id,plan_active,valid_from,valid_to from {{ ref('stg_readership__contact_entitlement') }}

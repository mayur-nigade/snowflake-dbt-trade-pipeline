select business_key as order_key, payload:O_CUSTKEY::number as customer_key, payload:O_TOTALPRICE::number(18,2) as order_value, payload:O_ORDERDATE::date as order_date
from {{ source('silver','CURRENT_EVENTS') }} where source_table='ORDERS' and op<>'D'

# ci/slim_ci.sh
set -euo pipefail
mkdir -p prod-state
snow stage copy @OPS.DBT.ARTIFACTS/prod/latest/manifest.json prod-state/ --connection ci
snow sql --connection ci --format json \
  -q "select to_varchar(current_timestamp(), 'YYYY-MM-DD HH24:MI:SS.FF3 TZHTZM') as ts" | jq -r '.[0].TS' > ci_start.txt
cd dbt
# 1. modified incremental models start from a zero-copy clone of their PROD build table
dbt clone --target ci --select "state:modified+,config.materialized:incremental" --state ../prod-state
# 2. build and test what changed; everything upstream resolves to PROD
dbt build --target ci --select state:modified+ --exclude package:dbt_project_evaluator \
          --defer --state ../prod-state --favor-state --fail-fast --vars '{"run_group": "ci"}'

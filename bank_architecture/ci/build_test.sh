#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../dbt"
: "${CI_MERGE_REQUEST_IID:?Set CI merge request id}"
: "${DBT_STATE_DIR:?Download last successful manifest first}"
dbt clone --target ci --select state:modified --state "$DBT_STATE_DIR"
dbt build --target ci --select state:modified+ --defer --state "$DBT_STATE_DIR" --vars '{"run_group":"ci"}'

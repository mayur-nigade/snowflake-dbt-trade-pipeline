#!/usr/bin/env bash
# ci/release.sh <env>
set -euo pipefail
ENV=$1; C="--connection ${ENV}"; TAG=${CI_COMMIT_TAG:-develop}
VARS="{\"release_tag\": \"${TAG}\", \"git_sha\": \"${CI_COMMIT_SHA}\"}"
ROOTS="OPS.ORCH.TSK_TRADES_ROOT OPS.ORCH.TSK_DAILY_ROOT OPS.ORCH.TSK_FINANCE_FILES OPS.ORCH.TSK_ARCHIVE_ROOT"

# 1. freeze: suspend every root, then wait until no graph is executing (max 60 minutes)
for T in $ROOTS; do snow sql $C -q "ALTER TASK ${T} SUSPEND"; done
ci/wait_for_graphs.sh "$ENV"

# 2. safety copies of the build tables this release touches and of the checkpoint table (PROD only)
[ "$ENV" = prod ] && ci/pre_release_clone.sh "$TAG"

# 3. objects the models need first: tables, new columns, procedures, control rows
schemachange deploy --config-folder schemachange --root-folder schemachange/pre --connection-name "$ENV" --vars "$VARS"

# 4. new version of the dbt project object
snow dbt deploy BANK_DP --source dbt --profiles-dir dbt --default-target "$ENV" --force $C

# 5. build what changed since the last release, then publish it
PREV=$(ci/last_successful_dbt_query_id.sh "$ENV")
snow sql $C -q "EXECUTE DBT PROJECT OPS.DBT.BANK_DP
  ARGS = 'build --select state:modified+ --exclude tag:semantic path:models/marts/dynamic --state ./imports/prev/target --target ${ENV} --vars ''{\"run_group\": \"release\"}'''
  DBT_VERSION = '1.9.4'
  IMPORTS = (SYSTEM\$LOCATE_DBT_ARTIFACTS('${PREV}') AS 'prev')"
snow sql $C -q "CALL OPS.DBT.SP_PUBLISH('release')"

# 6. objects that read published Gold: SEMANTIC secure views and dynamic tables (dbt), then
#    schemachange post: union views, DIM_CLIENT_CURRENT, semantic views, task definitions
snow sql $C -q "EXECUTE DBT PROJECT OPS.DBT.BANK_DP
  ARGS = 'build --selector release_views --target ${ENV} --vars ''{\"run_group\": \"release\"}''' DBT_VERSION = '1.9.4'"
schemachange deploy --config-folder schemachange --root-folder schemachange/post --connection-name "$ENV" --vars "$VARS"

# 7. smoke tests, then resume every graph with its children
ci/smoke_tests.sh "$ENV"
for T in $ROOTS; do snow sql $C -q "SELECT SYSTEM\$TASK_DEPENDENTS_ENABLE('${T}')"; done

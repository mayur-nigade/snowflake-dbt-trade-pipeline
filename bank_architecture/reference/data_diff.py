# ci/data_diff.py (condensed)
import json, os, snowflake.connector
ci_start = open("ci_start.txt").read().strip()
res  = json.load(open("dbt/target/run_results.json"))
man  = json.load(open("dbt/target/manifest.json"))
prod = json.load(open("prod-state/manifest.json"))
con  = snowflake.connector.connect(connection_name="ci")
AUDIT = {"DW_LOAD_TS", "DW_INVOCATION_ID", "DW_MODEL"}

def cols(db, schema, table):
    q = f"select column_name from {db}.information_schema.columns where table_schema = %s and table_name = %s"
    return {r[0] for r in con.cursor().execute(q, (schema.upper(), table.upper()))}

for r in res["results"]:
    uid = r["unique_id"]
    if not uid.startswith("model.") or r["status"] != "success" or uid not in prod["nodes"]:
        continue
    n, p = man["nodes"][uid], prod["nodes"][uid]
    if n["config"]["materialized"] not in ("table", "incremental"):
        continue
    ci_rel, pr_rel = (f'{x["database"]}.{x["schema"]}.{x["alias"]}' for x in (n, p))
    common = sorted((cols(n["database"], n["schema"], n["alias"]) & cols(p["database"], p["schema"], p["alias"])) - AUDIT)
    # rows both sides have certainly processed: source merged before the PROD checkpoint as of CI start
    bound = (f"src_merged_at <= (select committed_hwm from OPS.DBT.MODEL_CHECKPOINT at (timestamp => '{ci_start}'::timestamp_tz) "
             f"where model_name = '{n['name']}' and clock = 'MERGE')" if "SRC_MERGED_AT" in common
             else "1 = 1")   # models without src_merged_at: aggregates compare dates up to current_date - 2 (not shown)
    c = ", ".join(common)
    row = con.cursor().execute(f"""
      with ci as (select {c} from {ci_rel} where {bound}),
           pr as (select {c} from {pr_rel} at (timestamp => '{ci_start}'::timestamp_tz) where {bound})
      select (select count(*) from ci), (select count(*) from pr),
             (select hash_agg({c}) from ci) = (select hash_agg({c}) from pr)""").fetchone()
    # if the hashes differ: key-level MINUS on a 10,000-key sample, written to diff_report.md

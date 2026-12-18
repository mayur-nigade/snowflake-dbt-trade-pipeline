import argparse,pathlib,subprocess
p=argparse.ArgumentParser();p.add_argument('--release',required=True);p.add_argument('--update',action='store_true');a=p.parse_args()
if not a.release.replace('-','').replace('_','').isalnum():raise SystemExit('Use an alphanumeric release id')
root=pathlib.Path(__file__).resolve().parents[1]/'dbt'
subprocess.run(['dbt','deps','--project-dir',str(root)],check=True)
for f in sorted(root.rglob('*')):
 if not f.is_file() or any(x in f.relative_to(root).parts for x in ('target','logs','.git')) or f.name in ('profiles.yml','.user.yml'):continue
 dst=f"@OPS.DBT.PROJECT_FILES/{a.release}/{f.relative_to(root).parent.as_posix()}/"
 subprocess.run(['snow','sql','-q',f"PUT file://{f.as_posix()} {dst} AUTO_COMPRESS=FALSE OVERWRITE=FALSE"],check=True)
sql=(f"ALTER DBT PROJECT OPS.DBT.BANK_DP DEPLOY FROM '@OPS.DBT.PROJECT_FILES/{a.release}/'" if a.update else f"CREATE DBT PROJECT IF NOT EXISTS OPS.DBT.BANK_DP FROM '@OPS.DBT.PROJECT_FILES/{a.release}/' DBT_VERSION='1.9.4' DEFAULT_TARGET='prod'")
subprocess.run(['snow','sql','-q',sql],check=True)

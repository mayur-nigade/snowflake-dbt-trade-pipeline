import pathlib,re,json,sys
try: import yaml
except ImportError: raise SystemExit('Install PyYAML to run static check')
root=pathlib.Path(__file__).resolve().parents[1];dbt=root/'dbt'; errors=[]
for p in root.rglob('*.json'):
 try:json.loads(p.read_text())
 except Exception as e:errors.append(f'{p}: {e}')
for p in dbt.rglob('*.yml'):
 try:yaml.safe_load(p.read_text())
 except Exception as e:errors.append(f'{p}: {e}')
models={p.stem for p in (dbt/'models').rglob('*.sql')}|{'fct_commission_revenue'}|{p.stem for p in (dbt/'seeds').glob('*.csv')}|{s['name'] for s in yaml.safe_load((dbt/'snapshots/snapshots.yml').read_text())['snapshots']}
sources={(x['name'],t['name']) for x in yaml.safe_load((dbt/'models/sources.yml').read_text())['sources'] for t in x['tables']}
for p in dbt.rglob('*.sql'):
 for n in re.findall(r"\b(?:ref|pub)\(\s*'([^']+)'",p.read_text()):
  if n not in models:errors.append(f'{p}: unresolved model {n}')
 for a,b in re.findall(r"source\(\s*'([^']+)'\s*,\s*'([^']+)'",p.read_text()):
  if (a,b) not in sources:errors.append(f'{p}: unresolved source {a}.{b}')
entities=json.loads((root/'contracts/entities.json').read_text())
for k,e in entities.items():
 for col in e['keys']+[e['event_date']]:
  if col not in e['columns']:errors.append(f'{k}: missing key/date column {col}')
 if e['mode']=='FILE' and not e['path'].startswith('finance/load/'):errors.append(f'{k}: wrong finance prefix')
for p in (root/'sql').rglob('*.sql'):
 if p.read_text().count('$$')%2:errors.append(f'{p}: unmatched SQL procedure delimiter')
print(f'{len(models)} model/snapshot/seed names; {len(sources)} source relations; {len(entities)} entity contracts')
for err in errors:print(err)
print('Static reference check:', 'FAIL' if errors else 'PASS (not dbt compile or live SQL)')
sys.exit(bool(errors))

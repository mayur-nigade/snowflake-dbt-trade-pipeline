import argparse,csv,hashlib,json,pathlib,subprocess,decimal
p=argparse.ArgumentParser();p.add_argument('directory',type=pathlib.Path);p.add_argument('--upload',action='store_true');args=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[1]
entities=json.loads((root/'contracts/entities.json').read_text())
def esc(s):return "'"+str(s).replace("'","''")+"'"
registrations=[]
for ent,e in entities.items():
 folder=args.directory/e['path']
 if not folder.exists(): continue
 for f in sorted(folder.iterdir()):
  if not f.is_file(): continue
  rel=e['path']+f.name
  key='landingzone/bank_dp/'+rel
  if args.upload:
   # Existing CLI credential provider; no embedded keys. Do not overwrite immutable files.
   subprocess.run(['aws','s3api','put-object','--bucket','omera-ib-trade-lake','--key',key,'--body',str(f),'--if-none-match','*'],check=True)
  if e['mode']=='FILE':
   with f.open(newline='',encoding='utf-8-sig') as h:
    rows=list(csv.DictReader(h))
   amount=next((c for c in (rows[0].keys() if rows else []) if c.upper()=='AMOUNT_LOCAL'),None)
   total=sum((decimal.Decimal(r[amount] or '0') for r in rows),decimal.Decimal(0)) if amount else None
   digest=hashlib.sha256(f.read_bytes()).hexdigest()
   # External stage metadata normally includes object path from bucket. Confirm actual value in RAW and update if necessary.
   file_id=hashlib.sha256(key.encode()).hexdigest()
   registrations.append(f"INSERT INTO OPS.CONTROL.FILE_AUDIT (file_id,feed,entity,file_name,s3_key,stage_path,sha256,size_bytes,manifest_rows,manifest_amount,status,received_at) SELECT {esc(file_id)},{esc(e['name'])},{esc(ent)},{esc(f.name)},{esc(key)},{esc(key)},{esc(digest)},{f.stat().st_size},{len(rows)},{total if total is not None else 'NULL'},'VALIDATED',SYSDATE() WHERE NOT EXISTS(SELECT 1 FROM OPS.CONTROL.FILE_AUDIT WHERE file_id={esc(file_id)});")
print('\n'.join(registrations))

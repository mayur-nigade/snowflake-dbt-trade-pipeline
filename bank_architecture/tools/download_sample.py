import json,pathlib,subprocess,sys
root=pathlib.Path(__file__).resolve().parents[1]
out=pathlib.Path(sys.argv[1]).resolve()
for e in json.loads((root/'contracts/entities.json').read_text()).values():
 p=out/e['path'];p.mkdir(parents=True,exist_ok=True)
 subprocess.run(['snow','sql','-q',f"GET @OPS.CONTROL.SAMPLE_EXPORT/{e['path']} file://{p.as_posix()}/"],check=True)

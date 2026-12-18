# Lambda ValidateManifest: streams each file once (no full read into memory); counts CSV records, not newlines
import csv, hashlib, io, json, boto3
from decimal import Decimal
s3 = boto3.client("s3")
CONTRACTS = json.load(open(__import__("pathlib").Path(__file__).with_name("contracts.json")))     # built from contracts/<feed>.yaml at package time

class HashingStream(io.RawIOBase):
    def __init__(self, body):
        self.body, self.sha = body, hashlib.sha256()
    def readable(self):
        return True
    def readinto(self, buf):
        data = self.body.read(len(buf))
        self.sha.update(data)
        buf[:len(data)] = data
        return len(data)

def file_stats(bucket, key, amount_col):
    raw = HashingStream(s3.get_object(Bucket=bucket, Key=key)["Body"])
    text = io.TextIOWrapper(io.BufferedReader(raw, 8 * 1024 * 1024), encoding="utf-8", newline="")
    rows, total = 0, Decimal("0")
    for rec in csv.DictReader(text):                 # quoted fields with embedded newlines count once
        rows += 1
        if amount_col:
            total += Decimal(rec[amount_col] or "0")
    return raw.sha.hexdigest(), rows, total

def handler(event, _):
    b, key = event["bucket"], event["manifest_key"]
    man = json.loads(s3.get_object(Bucket=b, Key=key)["Body"].read())
    amount_col = CONTRACTS[man["feed"]].get("amount_col")
    for f in man["files"]:
        digest, rows, total = file_stats(b, f"landingzone/bank_dp/finance/inbound/{man['feed']}/{f['name']}", amount_col)
        if digest != f["sha256"]:
            return {"status": "QUARANTINE", "reason": f"checksum {f['name']}"}
        if rows != f["rows"]:
            return {"status": "QUARANTINE", "reason": f"row count {f['name']}: {rows} vs {f['rows']}"}
        if amount_col and total != Decimal(f["amount_total"]):
            return {"status": "QUARANTINE", "reason": f"amount total {f['name']}: {total} vs {f['amount_total']}"}
    return {"status": "OK", "feed": man["feed"], "files": [f["name"] for f in man["files"]]}

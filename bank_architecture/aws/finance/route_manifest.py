# Lambda: run after ValidateManifest; S3 copy only. Approval needed to deploy.
import json,boto3,os
s3=boto3.client('s3')
def handler(event,context):
 b=event['bucket']; man=json.loads(s3.get_object(Bucket=b,Key=event['manifest_key'])['Body'].read())
 status=event['validation']['status']; prefix='load' if status=='OK' else 'quarantine'
 paths=[]
 for f in man['files']:
  src=f"landingzone/bank_dp/finance/inbound/{man['feed']}/{f['name']}"
  dst=f"landingzone/bank_dp/finance/{prefix}/{man['feed']}/{f['name']}"
  s3.copy_object(Bucket=b,CopySource={'Bucket':b,'Key':src},Key=dst)
  paths.append(dict(f,stage_path=dst,status='VALIDATED' if status=='OK' else 'QUARANTINED'))
 return {'feed':man['feed'],'files':paths,'status':status}

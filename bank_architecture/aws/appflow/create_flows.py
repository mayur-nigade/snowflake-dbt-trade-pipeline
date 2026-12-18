import argparse,boto3
p=argparse.ArgumentParser();p.add_argument('--connector-profile',required=True);p.add_argument('--approved',action='store_true');a=p.parse_args()
if not a.approved: raise SystemExit('No AWS resources created. Pass --approved only after cost and security review.')
c=boto3.client('appflow')
for obj in ['Account','Contact','Coverage__c']:
 # Native Salesforce fields require a source-to-contract mapping before pipe activation.
 name='omera-bank-'+obj.lower().replace('_','-')
 c.create_flow(flowName=name,triggerConfig={'triggerType':'OnDemand'},sourceFlowConfig={'connectorType':'Salesforce','connectorProfileName':a.connector_profile,'sourceConnectorProperties':{'Salesforce':{'object':obj,'includeDeletedRecords':True}}},destinationFlowConfigList=[{'connectorType':'S3','destinationConnectorProperties':{'S3':{'bucketName':'omera-ib-trade-lake','bucketPrefix':'landingzone/bank_dp/appflow_unmapped/'+obj,'s3OutputFormatConfig':{'fileType':'PARQUET'}}}}],tasks=[{'sourceFields':[],'taskType':'Map_all','connectorOperator':{'Salesforce':'NO_OP'}}])

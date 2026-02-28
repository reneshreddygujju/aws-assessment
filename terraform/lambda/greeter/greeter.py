import json
import os
import uuid
import boto3
from datetime import datetime

def handler(event, context):
    # Get region dynamically from Lambda context
    region = os.environ.get('AWS_REGION', os.environ.get('REGION', 'unknown'))
    
    table_name = os.environ['DYNAMODB_TABLE']
    sns_topic_arn = os.environ['SNS_TOPIC_ARN']
    user_email = os.environ['USER_EMAIL']
    github_repo = os.environ['GITHUB_REPO']
    
    # Initialize clients with proper region
    dynamodb = boto3.resource('dynamodb', region_name=region)
    sns = boto3.client('sns', region_name='us-east-1')
    
    # Write to DynamoDB
    table = dynamodb.Table(table_name)
    record_id = str(uuid.uuid4())
    timestamp = datetime.utcnow().isoformat()
    
    table.put_item(
        Item={
            'id': record_id,
            'timestamp': timestamp,
            'region': region,
            'message': 'Greeting logged'
        }
    )
    
    # Publish to SNS
    sns_message = {
        'email': user_email,
        'source': 'Lambda',
        'region': region,
        'repo': github_repo
    }
    
    sns.publish(
        TopicArn=sns_topic_arn,
        Message=json.dumps(sns_message)
    )
    
    return {
        'statusCode': 200,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps({
            'message': 'Greeting processed successfully',
            'region': region,
            'recordId': record_id,
            'timestamp': timestamp
        })
    }

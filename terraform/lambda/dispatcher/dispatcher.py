import json
import os
import boto3

def handler(event, context):
    # Get region dynamically from Lambda context
    region = os.environ.get('AWS_REGION', os.environ.get('REGION', 'unknown'))
    
    cluster = os.environ['ECS_CLUSTER']
    task_definition = os.environ['ECS_TASK_DEFINITION']
    subnet_id = os.environ['SUBNET_ID']
    security_group_id = os.environ['SECURITY_GROUP_ID']
    
    # Initialize ECS client with proper region
    ecs = boto3.client('ecs', region_name=region)
    
    try:
        # Run ECS Fargate task
        response = ecs.run_task(
            cluster=cluster,
            taskDefinition=task_definition,
            launchType='FARGATE',
            networkConfiguration={
                'awsvpcConfiguration': {
                    'subnets': [subnet_id],
                    'securityGroups': [security_group_id],
                    'assignPublicIp': 'ENABLED'
                }
            }
        )
        
        task_arn = response['tasks'][0]['taskArn'] if response['tasks'] else None
        
        return {
            'statusCode': 200,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({
                'message': 'ECS task dispatched successfully',
                'region': region,
                'taskArn': task_arn
            })
        }
    except Exception as e:
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({
                'message': 'Failed to dispatch ECS task',
                'error': str(e),
                'region': region
            })
        }

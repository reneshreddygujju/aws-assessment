# Testing Guide

## Running Tests

```bash
cd test
pip install -r requirements.txt
python test_deployment.py --auto-outputs --password "YOUR_PASSWORD"
```

## What Gets Tested

1. **Authentication**: Cognito USER_PASSWORD_AUTH flow
2. **Endpoints**: `/greet` and `/dispatch` in both regions
3. **Region Verification**: Response region matches endpoint region
4. **Latency**: Geographic performance differences
5. **SNS Integration**: 8 messages sent to verification topic

## Expected Output

```
=== Step 1: Authenticating with Cognito ===
✓ Authentication successful

=== Step 2: Testing /greet Endpoints ===
✓ us-east-1 /greet successful (Latency: 245ms)
✓ eu-west-1 /greet successful (Latency: 512ms)

=== Step 3: Testing /dispatch Endpoints ===
✓ us-east-1 /dispatch successful
✓ eu-west-1 /dispatch successful

✓ All tests passed successfully!
```

## Manual Testing

### Get JWT Token

```bash
aws cognito-idp initiate-auth \
  --client-id YOUR_CLIENT_ID \
  --auth-flow USER_PASSWORD_AUTH \
  --auth-parameters USERNAME=your_email@example.com,PASSWORD=your_password \
  --region us-east-1
```

### Test Endpoints

```bash
TOKEN="your-jwt-token"

# Test /greet
curl -H "Authorization: $TOKEN" https://xxx.execute-api.us-east-1.amazonaws.com/greet
curl -H "Authorization: $TOKEN" https://xxx.execute-api.eu-west-1.amazonaws.com/greet

# Test /dispatch
curl -X POST -H "Authorization: $TOKEN" https://xxx.execute-api.us-east-1.amazonaws.com/dispatch
curl -X POST -H "Authorization: $TOKEN" https://xxx.execute-api.eu-west-1.amazonaws.com/dispatch
```

## Troubleshooting

### 401 Unauthorized
- JWT token expired (1 hour lifetime)
- Get new token with `initiate-auth`

### Lambda Errors
```bash
aws logs tail /aws/lambda/greeter-us-east-1 --follow
```

### ECS Task Failures
```bash
aws logs tail /ecs/dispatcher-us-east-1 --follow
aws ecs describe-tasks --cluster scenariounleash-us-east-1 --tasks TASK_ARN
```

### DynamoDB Issues
```bash
aws dynamodb scan --table-name GreetingLogs-us-east-1 --region us-east-1
```

### SNS Not Received
- Check Lambda IAM role has `sns:Publish` permission
- Check ECS task role has `sns:Publish` permission
- Verify SNS topic ARN is correct
- Check CloudWatch logs for errors

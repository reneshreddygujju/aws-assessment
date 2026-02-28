# ScenarioUnleash Multi-Region Infrastructure

Multi-region AWS infrastructure with centralized Cognito authentication, deployed to us-east-1 and eu-west-1.

## Architecture

```
Cognito (us-east-1) → API Gateway (both regions) → Lambda + ECS → DynamoDB + SNS
```

- **Authentication**: Cognito User Pool (us-east-1)
- **Compute**: API Gateway, Lambda, ECS Fargate (both regions)
- **Storage**: DynamoDB regional tables
- **Verification**: SNS messages to candidate verification topic

## Quick Start

```bash
# 1. Configure AWS credentials
export AWS_ACCESS_KEY_ID="your-key"
export AWS_SECRET_ACCESS_KEY="your-secret"

# 2. Update terraform/terraform.tfvars
user_email  = "your_email@example.com"
github_repo = "https://github.com/your-username/aws-assessment"

# 3. Deploy
cd terraform
terraform init
terraform apply

# 4. Test
cd ../test
pip install -r requirements.txt
python test_deployment.py --auto-outputs --password "$(cd ../terraform && terraform output -raw test_user_temp_password)"

# 5. Destroy
cd ../terraform
terraform destroy
```

## Project Structure

```
.
├── terraform/
│   ├── versions.tf          # Terraform version requirements
│   ├── providers.tf         # Multi-region provider config
│   ├── main.tf              # Module orchestration
│   ├── variables.tf         # Input variables
│   ├── outputs.tf           # Output values
│   ├── modules/
│   │   ├── cognito/        # Cognito User Pool
│   │   ├── regional/       # Regional compute stack
│   │   └── lambda/         # Lambda function module
│   └── lambda/
│       ├── greeter/        # /greet endpoint
│       └── dispatcher/     # /dispatch endpoint
├── test/
│   └── test_deployment.py  # Automated integration tests
├── .github/workflows/
│   └── deploy.yml          # CI/CD pipeline
└── README.md
```

## Multi-Region Strategy

Uses Terraform provider aliasing for identical regional deployments:

```hcl
# providers.tf
provider "aws" {
  region = "us-east-1"  # Primary
}

provider "aws" {
  alias  = "secondary"
  region = "eu-west-1"  # Secondary
}

# main.tf
module "regional_eu_west_1" {
  source = "./modules/regional"
  providers = { aws = aws.secondary }
  ...
}
```

## Testing

The test script:
1. Authenticates with Cognito (USER_PASSWORD_AUTH)
2. Calls `/greet` and `/dispatch` in both regions concurrently
3. Verifies region matches endpoint
4. Measures latency differences
5. Sends 8 SNS messages to verification topic

Expected messages:
- 4 from Lambda (2 per region): `{"email":"...","source":"Lambda","region":"...","repo":"..."}`
- 4 from ECS (2 per region): `{"email":"...","source":"ECS","region":"...","repo":"..."}`

## CI/CD Pipeline

GitHub Actions workflow includes:
- Terraform fmt and validate
- Security scanning (tfsec, Checkov)
- Infrastructure plan
- Automated deployment
- Integration testing

## Troubleshooting

**401 Unauthorized**: JWT token expired, re-authenticate
**ECS task fails**: Check CloudWatch logs at `/ecs/dispatcher-{region}`
**Terraform errors**: Run `terraform refresh`

## Resources Created

- Cognito: 1 User Pool, 1 Client, 1 User (us-east-1)
- Per Region (×2): 1 API Gateway, 2 Lambdas, 1 DynamoDB, 1 ECS Cluster, 1 VPC
- Total: 52 AWS resources

## Cost

~$0.10 for testing, ~$5-10/month if left running. **Destroy immediately after testing.**

## Requirements Met

✅ Cognito User Pool in us-east-1  
✅ Multi-region deployment (us-east-1, eu-west-1)  
✅ API Gateway with Cognito authorizer  
✅ Lambda /greet → DynamoDB + SNS  
✅ Lambda /dispatch → ECS Fargate  
✅ ECS task → SNS  
✅ Cost-optimized networking  
✅ Automated test script  
✅ CI/CD pipeline with security scanning  

#!/bin/bash
set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║     Pre-Deployment Verification Script                    ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

ERRORS=0
WARNINGS=0

# Check 1: terraform.tfvars exists
echo -e "${BLUE}[1/10] Checking terraform.tfvars...${NC}"
if [ -f "terraform/terraform.tfvars" ]; then
    echo -e "${GREEN}✓ terraform.tfvars exists${NC}"
    
    # Check if email is set
    if grep -q "your_email@example.com" terraform/terraform.tfvars; then
        echo -e "${RED}✗ Email not updated (still using example)${NC}"
        ERRORS=$((ERRORS + 1))
    else
        echo -e "${GREEN}✓ Email appears to be customized${NC}"
    fi
    
    # Check if repo is set
    if grep -q "your-username/aws-assessment" terraform/terraform.tfvars; then
        echo -e "${RED}✗ GitHub repo not updated (still using example)${NC}"
        ERRORS=$((ERRORS + 1))
    else
        echo -e "${GREEN}✓ GitHub repo appears to be customized${NC}"
    fi
else
    echo -e "${RED}✗ terraform.tfvars not found${NC}"
    echo -e "${YELLOW}  Create it from terraform.tfvars.example${NC}"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# Check 2: No hardcoded regions in Lambda code
echo -e "${BLUE}[2/10] Checking for hardcoded regions in Lambda...${NC}"
if grep -r "us-east-1\|eu-west-1" terraform/lambda/ --include="*.py" | grep -v "region_name='us-east-1'" | grep -v "# " | grep -v "sns"; then
    echo -e "${YELLOW}⚠ Found potential hardcoded regions in Lambda code${NC}"
    WARNINGS=$((WARNINGS + 1))
else
    echo -e "${GREEN}✓ No hardcoded regions found in Lambda code${NC}"
fi
echo ""

# Check 3: SNS payload format
echo -e "${BLUE}[3/10] Checking SNS payload format...${NC}"
if grep -q "'email':" terraform/lambda/greeter/greeter.py && \
   grep -q "'source': 'Lambda'" terraform/lambda/greeter/greeter.py && \
   grep -q "'region':" terraform/lambda/greeter/greeter.py && \
   grep -q "'repo':" terraform/lambda/greeter/greeter.py; then
    echo -e "${GREEN}✓ Lambda SNS payload format correct${NC}"
else
    echo -e "${RED}✗ Lambda SNS payload format incorrect${NC}"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# Check 4: Cognito authorizer points to us-east-1
echo -e "${BLUE}[4/10] Checking Cognito authorizer configuration...${NC}"
if grep -q "cognito-idp.us-east-1.amazonaws.com" terraform/modules/regional/main.tf; then
    echo -e "${GREEN}✓ Cognito authorizer correctly points to us-east-1${NC}"
else
    echo -e "${RED}✗ Cognito authorizer not pointing to us-east-1${NC}"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# Check 5: IAM policies not using wildcards
echo -e "${BLUE}[5/10] Checking IAM policies for wildcards...${NC}"
if grep -r '"Action": "\*"' terraform/ --include="*.tf" || \
   grep -r '"Resource": "\*"' terraform/ --include="*.tf"; then
    echo -e "${RED}✗ Found wildcard IAM permissions${NC}"
    ERRORS=$((ERRORS + 1))
else
    echo -e "${GREEN}✓ No wildcard IAM permissions found${NC}"
fi
echo ""

# Check 6: Multi-region provider setup
echo -e "${BLUE}[6/10] Checking multi-region provider setup...${NC}"
if grep -q 'alias.*=.*"secondary"' terraform/providers.tf && \
   grep -q 'aws.secondary' terraform/main.tf; then
    echo -e "${GREEN}✓ Multi-region provider aliases configured${NC}"
else
    echo -e "${RED}✗ Multi-region provider setup incorrect${NC}"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# Check 7: Test script has region assertion
echo -e "${BLUE}[7/10] Checking test script region assertion...${NC}"
if grep -q "region_match.*=.*response_region.*==.*region" test/test_deployment.py; then
    echo -e "${GREEN}✓ Test script asserts region match${NC}"
else
    echo -e "${YELLOW}⚠ Test script may not assert region match${NC}"
    WARNINGS=$((WARNINGS + 1))
fi
echo ""

# Check 8: CI/CD pipeline has required steps
echo -e "${BLUE}[8/10] Checking CI/CD pipeline...${NC}"
if grep -q "terraform fmt" .github/workflows/deploy.yml && \
   grep -q "terraform validate" .github/workflows/deploy.yml && \
   grep -q "tfsec\|checkov" .github/workflows/deploy.yml; then
    echo -e "${GREEN}✓ CI/CD pipeline has required steps${NC}"
else
    echo -e "${RED}✗ CI/CD pipeline missing required steps${NC}"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# Check 9: Documentation mentions destroy
echo -e "${BLUE}[9/10] Checking documentation for destroy instructions...${NC}"
if grep -q "terraform destroy" README.md; then
    echo -e "${GREEN}✓ Documentation includes destroy instructions${NC}"
else
    echo -e "${YELLOW}⚠ Documentation may not mention infrastructure teardown${NC}"
    WARNINGS=$((WARNINGS + 1))
fi
echo ""

# Check 10: AWS credentials set
echo -e "${BLUE}[10/10] Checking AWS credentials...${NC}"
if [ -n "$AWS_ACCESS_KEY_ID" ] && [ -n "$AWS_SECRET_ACCESS_KEY" ]; then
    echo -e "${GREEN}✓ AWS credentials are set${NC}"
else
    echo -e "${YELLOW}⚠ AWS credentials not set in environment${NC}"
    echo -e "${YELLOW}  Set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY${NC}"
    WARNINGS=$((WARNINGS + 1))
fi
echo ""

# Summary
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}                    Verification Summary                    ${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
echo ""

if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    echo -e "${GREEN}✓ All checks passed! Ready to deploy.${NC}"
    echo ""
    echo -e "${BLUE}Next steps:${NC}"
    echo -e "  1. cd terraform"
    echo -e "  2. terraform init"
    echo -e "  3. terraform apply"
    echo -e "  4. cd ../test"
    echo -e "  5. python test_deployment.py --auto-outputs --password YOUR_PASSWORD"
    echo -e "  6. cd ../terraform && terraform destroy"
    exit 0
elif [ $ERRORS -eq 0 ]; then
    echo -e "${YELLOW}⚠ $WARNINGS warning(s) found${NC}"
    echo -e "${YELLOW}  Review warnings above, but you can proceed with deployment${NC}"
    exit 0
else
    echo -e "${RED}✗ $ERRORS error(s) found${NC}"
    if [ $WARNINGS -gt 0 ]; then
        echo -e "${YELLOW}⚠ $WARNINGS warning(s) found${NC}"
    fi
    echo -e "${RED}  Fix errors above before deploying${NC}"
    exit 1
fi

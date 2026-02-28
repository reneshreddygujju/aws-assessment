#!/bin/bash
set -e

echo "=== ScenarioUnleash Infrastructure Setup ==="
echo ""

# Check prerequisites
echo "Checking prerequisites..."

if ! command -v terraform &> /dev/null; then
    echo "❌ Terraform not found. Please install Terraform >= 1.0"
    exit 1
fi
echo "✓ Terraform found: $(terraform version | head -n1)"

if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI not found. Please install AWS CLI"
    exit 1
fi
echo "✓ AWS CLI found: $(aws --version)"

if ! command -v python3 &> /dev/null; then
    echo "❌ Python 3 not found. Please install Python 3.8+"
    exit 1
fi
echo "✓ Python found: $(python3 --version)"

echo ""
echo "=== Configuration ==="

# Get user inputs
read -p "Enter your email address: " USER_EMAIL
read -p "Enter your GitHub repository URL: " GITHUB_REPO

# Create terraform.tfvars
cat > terraform/terraform.tfvars <<EOF
user_email  = "$USER_EMAIL"
github_repo = "$GITHUB_REPO"
EOF

echo "✓ Created terraform/terraform.tfvars"

# Install Python dependencies
echo ""
echo "Installing Python dependencies..."
pip3 install -r test/requirements.txt
echo "✓ Python dependencies installed"

echo ""
echo "=== Ready to Deploy ==="
echo ""
echo "Next steps:"
echo "1. Configure AWS credentials:"
echo "   export AWS_ACCESS_KEY_ID=your-key"
echo "   export AWS_SECRET_ACCESS_KEY=your-secret"
echo ""
echo "2. Deploy infrastructure:"
echo "   cd terraform"
echo "   terraform init"
echo "   terraform plan"
echo "   terraform apply"
echo ""
echo "3. Get temporary password:"
echo "   terraform output -raw cognito_user_pool_client_id"
echo "   # Check AWS Console for temp password or reset it"
echo ""
echo "4. Run tests:"
echo "   cd ../test"
echo "   python3 test_deployment.py --auto-outputs --password YOUR_PASSWORD"
echo ""
echo "5. Destroy infrastructure:"
echo "   cd ../terraform"
echo "   terraform destroy"

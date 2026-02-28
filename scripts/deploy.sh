#!/bin/bash
set -e

echo "=== Deploying ScenarioUnleash Infrastructure ==="
echo ""

cd terraform

echo "Initializing Terraform..."
terraform init

echo ""
echo "Planning deployment..."
terraform plan

echo ""
read -p "Apply this plan? (yes/no): " CONFIRM

if [ "$CONFIRM" = "yes" ]; then
    echo ""
    echo "Applying infrastructure..."
    terraform apply -auto-approve
    
    echo ""
    echo "=== Deployment Complete ==="
    echo ""
    echo "Outputs:"
    terraform output
    
    echo ""
    echo "Next steps:"
    echo "1. Note the Cognito User Pool ID and Client ID above"
    echo "2. Get the temporary password from AWS Console or use:"
    echo "   terraform output -raw test_user_temp_password"
    echo "3. Run the test script:"
    echo "   cd ../test"
    echo "   python3 test_deployment.py --auto-outputs --password YOUR_PASSWORD"
else
    echo "Deployment cancelled."
fi

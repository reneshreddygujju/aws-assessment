#!/bin/bash
set -e

echo "=== Destroying ScenarioUnleash Infrastructure ==="
echo ""
echo "⚠️  WARNING: This will destroy all resources in both regions!"
echo ""

cd terraform

read -p "Are you sure you want to destroy all infrastructure? (yes/no): " CONFIRM

if [ "$CONFIRM" = "yes" ]; then
    echo ""
    echo "Destroying infrastructure..."
    terraform destroy -auto-approve
    
    echo ""
    echo "=== Infrastructure Destroyed ==="
    echo "All resources have been removed."
else
    echo "Destruction cancelled."
fi

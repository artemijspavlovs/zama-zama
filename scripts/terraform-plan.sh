#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_DIR="$SCRIPT_DIR/../terraform"

echo "=== Terraform Plan Script ==="
echo "This script generates a Terraform plan and dependency graph"
echo ""

cd "$TERRAFORM_DIR"

if [ ! -f "terraform.tfvars" ]; then
    echo "Error: terraform.tfvars not found"
    echo "Please create terraform.tfvars based on terraform.tfvars.example"
    exit 1
fi

echo "Initializing Terraform..."
terraform init -upgrade

echo "Validating Terraform configuration..."
terraform validate

echo "Generating Terraform plan..."
terraform plan -out=tfplan -input=false | tee plan.txt

echo "Generating dependency graph..."
terraform graph > graph.dot

if command -v dot &> /dev/null; then
    echo "Converting graph to PNG..."
    dot -Tpng graph.dot -o graph.png
    echo "Graph saved to graph.png"
else
    echo "Warning: graphviz not installed. Install it to generate PNG graph:"
    echo "  macOS: brew install graphviz"
    echo "  Ubuntu: sudo apt-get install graphviz"
    echo "Graph DOT file saved to graph.dot"
fi

echo ""
echo "=== Plan Generation Complete ==="
echo "Plan saved to: plan.txt"
echo "Graph saved to: graph.dot (and graph.png if graphviz is installed)"
echo ""
echo "To apply this plan, run:"
echo "  cd $TERRAFORM_DIR && terraform apply tfplan"

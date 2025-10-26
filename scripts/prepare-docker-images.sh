#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$SCRIPT_DIR/.."
unset AWS_ACCESS_KEY_ID
unset AWS_SECRET_ACCESS_KEY

echo "=== Deployment Script ==="
echo ""

command -v docker >/dev/null 2>&1 || { echo "Error: docker is required but not installed."; exit 1; }
command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI is required but not installed."; exit 1; }
command -v terraform >/dev/null 2>&1 || { echo "Error: terraform is required but not installed."; exit 1; }

if [ -f "$PROJECT_ROOT/.env" ]; then
    echo "Loading environment variables from .env..."
    export $(cat "$PROJECT_ROOT/.env" | grep -v '^#' | xargs)
fi

unset DOCKER_HOST
docker context use desktop-linux          
docker buildx use multiplatform-builder         

# Set AWS profile
export AWS_PROFILE=${AWS_PROFILE:-private-admin}
echo "Using AWS Profile: $AWS_PROFILE"

AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION=${AWS_REGION:-eu-central-1}
ECR_REGISTRY="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"

echo "AWS Account: $AWS_ACCOUNT_ID"
echo "AWS Region: $AWS_REGION"
echo ""

echo "Creating ECR repositories..."
aws ecr describe-repositories --repository-names persons-api >/dev/null 2>&1 || \
    aws ecr create-repository --repository-name persons-api --region $AWS_REGION
aws ecr describe-repositories --repository-names kong-gateway >/dev/null 2>&1 || \
    aws ecr create-repository --repository-name kong-gateway --region $AWS_REGION

echo "Logging in to ECR..."
aws ecr get-login-password --region $AWS_REGION | \
    docker login --username AWS --password-stdin $ECR_REGISTRY

echo "Building and pushing API image..."
cd "$PROJECT_ROOT/api"
docker buildx build --platform linux/amd64 -t $ECR_REGISTRY/persons-api:latest --push .

echo "Building and pushing Gateway image..."
cd "$PROJECT_ROOT/gateway"
docker buildx build --platform linux/amd64 -t $ECR_REGISTRY/kong-gateway:latest --push .

echo ""
echo "=== Docker Images Pushed Successfully ==="
echo "API Image: $ECR_REGISTRY/persons-api:latest"
echo "Gateway Image: $ECR_REGISTRY/kong-gateway:latest"
echo ""
echo "Next steps:"
echo "1. Update terraform/terraform.tfvars with the ECR image URLs"
echo "2. Run ./scripts/terraform-plan.sh to generate a plan"
echo "3. Review the plan and apply with: cd terraform && terraform apply tfplan"

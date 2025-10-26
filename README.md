# Persons API Platform

Covers the technical assignment for the platform engineering role at Zama.

[![Architecture](docs/ARCHITECTURE.md)](docs/ARCHITECTURE.md) | [![Operations](docs/OPERATIONS.md)](docs/OPERATIONS.md) | [![Reflections](docs/IMPROVEMENTS.md)](docs/IMPROVEMENTS.md)

## Overview

This project implements a complete API platform with:
- **API Service**: OpenAPI Mock server with Persons API specification
- **API Gateway**: Kong Gateway with authentication, rate limiting, and request size controls
- **Infrastructure**: AWS ECS Fargate with multi-AZ high availability
- **Observability**: CloudWatch metrics, logs, dashboards, and alerts
- **Security**: API key authentication, secrets management, network isolation
- **IaC**: Terraform modules for reproducible deployments

## Architecture

```mermaid
graph LR
    Client[Client] -->|HTTPS| ALB[AWS ALB]
    ALB -->|HTTP| Kong[Kong Gateway]
    Kong -->|Proxy| API[OpenAPI Mock]
    Kong -.->|Logs| CW[CloudWatch]
    API -.->|Logs| CW
    CW -.->|Alerts| SNS[SNS/Email]

    style Kong fill:#1e88e5
    style API fill:#43a047
    style CW fill:#ff6f00
```

**Full architecture diagram**: See [ARCHITECTURE.md](docs/ARCHITECTURE.md)

## Quick Start

### Local Development

The readme assume you're using the default docker context, if you have set up a custom context, you need to set the DOCKER_HOST environment variable to the custom context.

```bash
unset DOCKER_HOST
docker context use $YOUR_CONTEXT_NAME
```

```bash
docker-compose up -d

curl http://localhost:8000/healthz
curl -H "X-API-Key: YOUR_API_KEY" http://localhost:8000/persons

docker-compose logs -f gateway api

docker-compose down --remove-orphans --volumes
```

### AWS Deployment

```bash
# 1. Build and push containers to ECR
./scripts/prepare-docker-images.sh

# 2. Configure Terraform variables
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform.tfvars with your values

# 3. Generate and review plan
./scripts/terraform-plan.sh
# Review plan.txt and graph.png

# 4. Deploy infrastructure
cd terraform
terraform apply tfplan

# 5. Test deployment
ALB_DNS=$(terraform output -raw alb_dns_name)
curl http://$ALB_DNS/healthz
curl -H "X-API-Key: your-api-key" http://$ALB_DNS/persons
```

## Monitoring

### CloudWatch Dashboard

Access via AWS Console or Terraform output URL. Includes:
- Request rate and count
- HTTP status code distribution
- Response time (avg, p50, p95, p99)
- Target health
- ECS resource utilization
- Task count

### CloudWatch Alarms

| Alarm               | Threshold              | Action           |
|---------------------|------------------------|------------------|
| High 5xx Errors     | >10/min for 2 min      | SNS notification |
| High Latency        | >1s avg for 2 min      | SNS notification |
| Unhealthy Targets   | <1 healthy for 2 min   | SNS notification |
| High CPU            | >85% for 5 min         | SNS notification |
| High Memory         | >85% for 5 min         | SNS notification |

### Local Development

- Simplified setup with just API and Gateway containers
- View logs with `docker-compose logs -f`
- Kong Admin API available at http://localhost:8001

## Operations

### Local Development

```bash
# Start services
docker-compose up -d

# Rebuild after changes
docker-compose up -d --build

# View logs
docker-compose logs -f gateway

# Restart specific service
docker-compose restart gateway

# Stop all services
docker-compose down
```

### AWS Operations

```bash
# View service status
aws ecs describe-services \
  --cluster persons-api-dev \
  --services persons-api-dev

# View logs
aws logs tail /ecs/persons-api-dev/gateway --follow

# Scale service
aws ecs update-service \
  --cluster persons-api-dev \
  --service persons-api-dev \
  --desired-count 4

# Force new deployment
aws ecs update-service \
  --cluster persons-api-dev \
  --service persons-api-dev \
  --force-new-deployment
```

**Full operations guide**: See [OPERATIONS.md](docs/OPERATIONS.md)

## Terraform Outputs

After deployment, Terraform provides:

```bash
cd terraform

# Get all outputs
terraform output

# Get ALB DNS name
terraform output alb_dns_name

# Get CloudWatch dashboard URL
terraform output cloudwatch_dashboard_url

# Get API key secret ARN
terraform output api_key_secret_arn
```

## Documentation

- **[ARCHITECTURE.md](docs/ARCHITECTURE.md)**: Detailed system design, component descriptions, data flow, network architecture
- **[OPERATIONS.md](docs/OPERATIONS.md)**: How to run locally, deploy to AWS, monitor, handle incidents, troubleshoot
- **[REFLECTIONS.md](docs/REFLECTIONS.md)**: "If I had more time" improvements and AI assistance reflections

# Reflections

## If I Had More Time aka making production ready

Taking this platform to production would require additional security layers. AWS WAF would protect against common web exploits, while mutual TLS between services would ensure encrypted communication. Network flow logs and SIEM integration would enable security analysis and threat detection.

Moving to Kubernetes would unlock sophisticated deployment patterns. Helm or Kustomize for deployment management, OPA Gatekeeper for policy enforcement, ExternalDNS for automated DNS management, cert-manager for TLS certificates, and SOPS for encrypting secrets both in Git and as Kubernetes Secret resources.

A comprehensive CI/CD pipeline with ArgoCD would enable GitOps-driven deployments. Workload identity federation would eliminate long-lived credentials, while multi-environment promotion workflows would enable progressive rollouts with automated testing gates.

Testing would include Trivy for container vulnerability scanning, OWASP ZAP for API security testing, and k6 for load testing to validate performance and establish SLOs.

For observability, I prefer the open source stack of Grafana, Prometheus, and Loki over CloudWatch for vendor independence and richer capabilities. HashiCorp Vault with its policy framework offers superior secrets management compared to AWS Secrets Manager.

## AI Coding Assistance

I used Claude to generate the boilerplate code for the Terraform modules, documentation, testing scripts diagrams. While mostly accurate and helpful, it sill required minor adjustments. The most effective approach was to continuously improve the plan create by AI until it matches the requirement, then applying it and making slight adjustments as needed. This almost completely removed the 'monkey job'.
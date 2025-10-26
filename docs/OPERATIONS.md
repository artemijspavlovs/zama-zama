# Operations Guide

## Table of Contents
- [Running Locally](#running-locally)
- [Deployment to AWS](#deployment-to-aws)
- [Monitoring & Observability](#monitoring--observability)
- [Incident Response](#incident-response)
- [Common Operations](#common-operations)
- [Troubleshooting](#troubleshooting)

---

## Running Locally

### Quick Start

1. **Start all services**:

   ```bash
   docker-compose up -d # remove the -d if you want to see the logs in real time
   ```

2. **Verify services are healthy**:

   ```bash
   docker-compose ps
   ```
   All services should show "Up" and "healthy" status.

3. **Test the API**:

   ```bash
   ./scripts/test-local.sh
   ```

   This automated test script will verify:
   - ✅ Health endpoint is accessible (200 response)
   - ✅ Authenticated endpoints work with API key
   - ✅ Authentication is enforced (401 without key)
   - ✅ Rate limiting is working (3 req/sec limit)
   - ✅ Health endpoint is not rate limited

   For manual testing:
   ```bash
   # Health check (no API key required)
   curl http://localhost:8000/healthz

   # List persons (requires API key)
   curl -H "X-API-Key: YOUR_API_KEY" http://localhost:8000/persons

   # Get person by ID
   curl -H "X-API-Key: YOUR_API_KEY" http://localhost:8000/persons/123
   ```

4. **Access Kong Admin API** (optional):

   - Kong Admin API: http://localhost:8001

5. **View logs**:
   ```bash
   # All services
   docker-compose logs -f

   # Specific service
   docker-compose logs -f gateway
   docker-compose logs -f api
   ```

6. **Stop services**:
   ```bash
   docker-compose down
   ```

---

## Deployment to AWS

### Initial Setup

1. **Configure variables**:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

### Build and Push Container Images

```bash
./scripts/deploy.sh
```

This script will:
- Create ECR repositories
- Build Docker images
- Push images to ECR
- Output the image URLs for terraform.tfvars

### Deploy Infrastructure

1. **Generate and review plan**:
   ```bash
   ./scripts/terraform-plan.sh
   ```
   Review the `plan.txt` file to understand what will be created.

2. **Apply the plan**:
   ```bash
   cd terraform
   terraform apply tfplan
   ```

3. **Get outputs**:
   ```bash
   terraform output
   ```
   Note the ALB DNS name for accessing your API.

4. **Confirm SNS subscription**:
   Check your email and confirm the SNS subscription for alerts.

### Verify Deployment

```bash
ALB_DNS=$(cd terraform && terraform output -raw alb_dns_name)

# Health check
curl http://$ALB_DNS/healthz

# API call with key
curl -H "X-API-Key: your-api-key" http://$ALB_DNS/persons
```

---

## Monitoring & Observability

### CloudWatch Dashboard

Access via AWS Console or use the URL from Terraform output:
```bash
cd terraform && terraform output cloudwatch_dashboard_url
```

**Key Metrics**:
- **Request Count**: Total requests per minute
- **HTTP Status Codes**: Distribution of 2xx, 4xx, 5xx responses
- **Response Time**: Average, p50, p95, p99 latencies
- **Target Health**: Healthy vs unhealthy target count
- **ECS Resource Utilization**: CPU and memory usage
- **Task Count**: Desired, running, pending tasks

### CloudWatch Logs

```bash
# View API logs
aws logs tail /ecs/persons-api-dev/api --follow

# View Gateway logs
aws logs tail /ecs/persons-api-dev/gateway --follow

# Search for errors
aws logs filter-pattern /ecs/persons-api-dev/gateway --filter-pattern "ERROR"
```

### CloudWatch Alarms

Active alarms will send emails via SNS when triggered:

| Alarm | Threshold | Description |
|-------|-----------|-------------|
| High 5xx Errors | >10 errors/min for 2 min | Backend service errors |
| High Latency | >1s avg for 2 min | Slow response times |
| Unhealthy Targets | <1 healthy for 2 min | Service unavailable |
| High CPU | >85% for 5 min | Resource constraint |
| High Memory | >85% for 5 min | Memory pressure |

### Local Monitoring (Docker Compose)

Local environment includes:
- Container logs via `docker-compose logs -f`
- Kong Admin API at http://localhost:8001
- Direct access to gateway and API containers for debugging

---

## Incident Response

### Service Down (All Targets Unhealthy)

**Symptoms**: Alarm "unhealthy-targets" firing, 503 errors

**Steps**:
1. Check ECS service status:
   ```bash
   aws ecs describe-services \
     --cluster persons-api-dev \
     --services persons-api-dev
   ```

2. Check task health:
   ```bash
   aws ecs list-tasks \
     --cluster persons-api-dev \
     --service-name persons-api-dev

   aws ecs describe-tasks \
     --cluster persons-api-dev \
     --tasks <task-arn>
   ```

3. Check CloudWatch logs for errors
4. If tasks are failing to start, check:
   - Image availability in ECR
   - IAM role permissions
   - Security group rules
   - Subnet routes to NAT gateway

5. Force new deployment:
   ```bash
   aws ecs update-service \
     --cluster persons-api-dev \
     --service persons-api-dev \
     --force-new-deployment
   ```

### High Error Rate (5xx Errors)

**Symptoms**: Alarm "high-5xx-errors" firing

**Steps**:
1. Check application logs for errors
2. Verify backend service (OpenAPI Mock) is responding
3. Check Kong configuration
4. Verify network connectivity between containers
5. Check resource utilization (CPU/memory)

**Rollback**:
```bash
# Get previous task definition
aws ecs describe-task-definition \
  --task-definition persons-api-dev \
  --query 'taskDefinition.revision'

# Update service to use previous revision
aws ecs update-service \
  --cluster persons-api-dev \
  --service persons-api-dev \
  --task-definition persons-api-dev:<previous-revision>
```

### High Latency

**Symptoms**: Alarm "high-latency" firing, slow responses

**Steps**:
1. Check CloudWatch metrics for bottlenecks:
   - ECS CPU/Memory utilization
   - ALB target response time
2. Check for rate limiting (not the issue if latency is high)
3. Scale up if resource-constrained:
   ```bash
   aws ecs update-service \
     --cluster persons-api-dev \
     --service persons-api-dev \
     --desired-count 4
   ```
4. Review application logs for slow operations

### Rate Limiting Triggered Frequently

**Symptoms**: Many 429 responses in logs

**Steps**:
1. Identify which consumer is hitting limits:
   ```bash
   aws logs filter-pattern /ecs/persons-api-dev/gateway \
     --filter-pattern "429"
   ```
2. Determine if it's legitimate traffic or abuse
3. If legitimate, consider increasing limits in `gateway/kong.yml`
4. If abuse, block the consumer or add IP-based rate limiting

### High CPU/Memory Utilization

**Symptoms**: Alarms firing, auto-scaling triggered

**Steps**:
1. Verify auto-scaling is working:
   ```bash
   aws application-autoscaling describe-scalable-targets \
     --service-namespace ecs
   ```
2. Check if sustained high load or spike
3. If sustained, consider increasing task CPU/memory in Terraform:
   ```hcl
   gateway_cpu    = 1024
   gateway_memory = 2048
   ```
4. Apply changes via Terraform

---

## Common Operations

### Update API Key

```bash
# Update secret in Secrets Manager
aws secretsmanager update-secret \
  --secret-id <secret-arn-from-terraform-output> \
  --secret-string '{"api_key":"new-secure-key"}'

# Update Kong configuration in gateway/kong.yml
# Rebuild and redeploy
```

### Scale Service

```bash
# Manual scaling
aws ecs update-service \
  --cluster persons-api-dev \
  --service persons-api-dev \
  --desired-count 5

# Update auto-scaling limits
aws application-autoscaling register-scalable-target \
  --service-namespace ecs \
  --scalable-dimension ecs:service:DesiredCount \
  --resource-id service/persons-api-dev/persons-api-dev \
  --min-capacity 2 \
  --max-capacity 20
```

### Update Configuration

1. Modify Terraform code or Kong config
2. Generate plan: `./scripts/terraform-plan.sh`
3. Review changes in `plan.txt`
4. Apply: `cd terraform && terraform apply tfplan`

### View Real-Time Metrics

```bash
# ECS service metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/ECS \
  --metric-name CPUUtilization \
  --dimensions Name=ClusterName,Value=persons-api-dev Name=ServiceName,Value=persons-api-dev \
  --start-time $(date -u -d '15 minutes ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 60 \
  --statistics Average

# ALB request count
aws cloudwatch get-metric-statistics \
  --namespace AWS/ApplicationELB \
  --metric-name RequestCount \
  --dimensions Name=LoadBalancer,Value=<alb-arn-suffix> \
  --start-time $(date -u -d '15 minutes ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 60 \
  --statistics Sum
```

---

## Troubleshooting

### Cannot Access API (Connection Refused)

**Check**:
1. Security group allows your IP
2. ALB is in "active" state
3. Target group has healthy targets
4. Route53/DNS is configured correctly (if using custom domain)

### API Returns 401 Unauthorized

**Check**:
1. API key is correct
2. Header name is `X-API-Key` (case-sensitive)
3. Kong configuration has correct consumer/key

### API Returns 502 Bad Gateway

**Check**:
1. Backend service (OpenAPI Mock) is running
2. Container health checks are passing
3. Network connectivity between Kong and API containers
4. Security group allows port 8080 within task

### Terraform Apply Fails

**Check**:
1. AWS credentials are valid
2. IAM permissions are sufficient
3. No resource name conflicts
4. Quota limits not exceeded

### High Costs

**Optimize**:
1. Use FARGATE_SPOT for non-prod environments
2. Reduce desired task count during off-hours
3. Shorten log retention (currently 7 days)
4. Remove NAT Gateways if not needed (use VPC endpoints)
5. Use reserved capacity for predictable workloads

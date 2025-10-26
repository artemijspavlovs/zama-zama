# Architecture Overview

## System Architecture Diagram

```mermaid
graph TB
    subgraph "Client Layer"
        Client[Client/Browser]
    end

    subgraph "AWS Cloud"
        subgraph "Public Subnet"
            ALB[Application Load Balancer<br/>Port 80/443]
            NAT[NAT Gateway]
        end

        subgraph "Private Subnet"
            subgraph "ECS Fargate Cluster"
                subgraph "Task Definition"
                    Kong[Kong Gateway<br/>Port 8000<br/>- API Key Auth<br/>- Rate Limiting<br/>- Request Size Limit]
                    API[OpenAPI Mock<br/>Port 8080<br/>Persons API Spec]
                    Kong -->|Health Check| API
                end
            end
        end

        subgraph "Security & Secrets"
            SecretsManager[AWS Secrets Manager<br/>API Keys]
            SG1[ALB Security Group<br/>Ingress: 80, 443]
            SG2[ECS Security Group<br/>Ingress: 8000 from ALB]
        end

        subgraph "Monitoring & Logging"
            CW[CloudWatch<br/>Logs & Metrics]
            Dashboard[CloudWatch Dashboard]
            Alarms[CloudWatch Alarms<br/>- High Error Rate<br/>- High Latency<br/>- Unhealthy Targets<br/>- CPU/Memory]
            SNS[SNS Topic<br/>Email Alerts]
            Alarms --> SNS
        end

    end

    subgraph "CI/CD"
        GitHub[GitHub Actions]
        ECR[Amazon ECR<br/>Container Registry]
        GitHub -->|Build & Push| ECR
        ECR -->|Pull Images| Kong
        ECR -->|Pull Images| API
    end

    Client -->|HTTPS Request| ALB
    ALB -->|Forward| Kong
    Kong -->|Proxy| API
    API -->|Response| Kong
    Kong -->|Response| ALB
    ALB -->|HTTPS Response| Client

    Kong -.->|Logs| CW
    API -.->|Logs| CW
    ALB -.->|Metrics| CW
    ECS -.->|Metrics| CW
    CW -.->|Display| Dashboard
    CW -.->|Trigger| Alarms

    Kong -.->|Fetch Secret| SecretsManager

    style Client fill:#e1f5ff
    style ALB fill:#ff9900
    style Kong fill:#1e88e5
    style API fill:#43a047
    style CW fill:#ff6f00
    style SecretsManager fill:#d32f2f
```

## Component Descriptions

### Ingress Layer
- **Application Load Balancer (ALB)**: Public-facing entry point with SSL/TLS termination
  - Health checks on `/healthz` endpoint
  - HTTP to HTTPS redirect (if certificate configured)
  - Target group routes to Kong Gateway on port 8000

### API Gateway Layer
- **Kong Gateway**: API management and policy enforcement
  - **Key Authentication Plugin**: Validates `X-API-Key` header on all routes except `/healthz`
  - **Rate Limiting Plugin**: 3 requests/second per consumer
  - **Request Size Limiting Plugin**: Max 10MB payload
  - **Correlation ID Plugin**: Adds request tracing

### Service Layer
- **OpenAPI Mock**: Mock API server serving Persons API spec
  - Returns static example responses from OpenAPI specification
  - Runs on port 8080
  - Health check endpoint available

### Compute Platform
- **ECS Fargate**: Serverless container orchestration
  - Task definition with two containers (Kong + API)
  - Container dependency: Kong waits for API to be healthy
  - Auto-scaling based on CPU (70%) and Memory (80%) utilization
  - Graceful shutdown with 30s stop timeout
  - Deployment circuit breaker for automatic rollback

### Security
- **AWS Secrets Manager**: Secure storage for API keys
- **Security Groups**:
  - ALB SG: Allows inbound 80/443 from internet
  - ECS SG: Allows inbound 8000 from ALB only
- **VPC**: Isolated network with public/private subnets
- **IAM Roles**: Least-privilege roles for ECS tasks

### Observability
- **CloudWatch Logs**: Structured JSON logs from containers
  - API logs: `/ecs/persons-api-dev/api`
  - Gateway logs: `/ecs/persons-api-dev/gateway`
  - 7-day retention
- **CloudWatch Metrics**: Key performance indicators
- **CloudWatch Dashboard**: Real-time visualization
- **CloudWatch Alarms**: Proactive alerting via SNS/Email
  - High 5xx error rate (>10 errors/min)
  - High latency (>1s average)
  - Unhealthy targets (<1 healthy)
  - High CPU (>85%)
  - High memory (>85%)

### Infrastructure as Code
- **Terraform**: Declarative infrastructure provisioning
  - Modular design (vpc, alb, ecs, monitoring)
  - Local state storage

## Data Flow

1. **Client Request**:
   - Client sends HTTPS request to ALB DNS name
   - ALB terminates SSL and forwards to Kong container

2. **Gateway Processing**:
   - Kong validates API key (except health endpoint)
   - Kong checks rate limits
   - Kong validates request size
   - Kong adds correlation ID for tracing

3. **Service Processing**:
   - Kong proxies request to OpenAPI Mock on localhost:8080
   - Mock returns static example response based on Persons API spec
   - Response flows back through Kong to ALB to client

4. **Observability**:
   - All logs sent to CloudWatch Logs
   - Metrics collected by CloudWatch
   - Alarms evaluate metrics and trigger SNS notifications

## Network Architecture

- **VPC**: 10.0.0.0/16
- **Public Subnets**: 10.0.101.0/24, 10.0.102.0/24 (2 AZs)
  - ALB deployed here
  - NAT Gateways deployed here
- **Private Subnets**: 10.0.1.0/24, 10.0.2.0/24 (2 AZs)
  - ECS tasks deployed here
  - No direct internet access (NAT for outbound)
- **VPC Endpoints**: S3 gateway endpoint for cost optimization

## High Availability

- **Multi-AZ Deployment**: Resources spread across 2 availability zones
- **Auto Scaling**: ECS service scales from 2 to 10 tasks
- **Health Checks**:
  - ALB health checks every 30s
  - Container health checks every 30s
- **Circuit Breaker**: Automatic rollback on failed deployments
- **Graceful Shutdown**: 30s for in-flight requests to complete

## Security Controls

1. **Network Security**: Private subnets, security groups, no public IPs on tasks
2. **API Security**: API key authentication, rate limiting
3. **Secrets Management**: Encrypted storage in Secrets Manager
4. **Least Privilege**: IAM roles with minimal required permissions
5. **Encryption**: Data encrypted in transit (HTTPS) and at rest (Secrets Manager)

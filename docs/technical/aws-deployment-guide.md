# AWS Native Deployment Guide

## Overview

This guide covers deploying Tamagui + Solito applications using AWS native services with full Terraform automation.

## Architecture Components

### Core Services

1. **AWS Cognito** - User authentication and management
2. **Amazon RDS (PostgreSQL)** - Primary database
3. **Amazon ECS Fargate** - Serverless container hosting
4. **Amazon ElastiCache (Redis)** - Caching and sessions
5. **Application Load Balancer** - Traffic distribution
6. **Amazon S3** - File storage and backups
7. **Amazon CloudWatch** - Monitoring and logging

### Supporting Services

- **AWS Lambda** - Cognito triggers and scheduled tasks
- **AWS Secrets Manager** - Secure credential storage
- **Amazon ECR** - Container image registry
- **AWS Certificate Manager** - SSL certificates
- **Amazon Route 53** - DNS management

## Deployment Options

### 1. ECS Fargate (Recommended)

**Best for**: Production applications with variable traffic

```bash
# Deploy with Fargate
terraform apply -var="infrastructure=ecs-fargate"
```

**Advantages**:
- Serverless (no EC2 management)
- Automatic scaling
- Pay per use
- High availability

**Cost**: ~\$70-100/month for typical usage

### 2. EC2 with Docker

**Best for**: Consistent workloads, more control

```bash
# Deploy with EC2
terraform apply -var="infrastructure=ec2-docker"
```

**Advantages**:
- Lower cost for consistent loads
- More control over environment
- Can use Reserved Instances

**Cost**: ~\$45-70/month with Reserved Instances

### 3. Lambda (Serverless)

**Best for**: Low-traffic or event-driven apps

```bash
# Deploy with Lambda
terraform apply -var="infrastructure=lambda"
```

**Advantages**:
- Zero cost when idle
- Infinite scaling
- No infrastructure management

**Cost**: Pay per request (\$0.20 per 1M requests)

## Cost Optimization Strategies

### 1. Use Savings Plans

Save 30-50% on compute costs:

```hcl
# Enable in terraform.tfvars
use_savings_plan = true
```

**Commitment Options**:
- 1-year: ~30% savings
- 3-year: ~50% savings

### 2. Spot Instances for Development

70% cheaper than on-demand:

```hcl
# Enable for non-production
use_spot_instances = true
```

### 3. Auto-Stop Development Resources

Stop resources during non-working hours:

```hcl
# Automatically configured for dev/staging
# Stops at 8 PM, starts at 8 AM on weekdays
```

### 4. Reserved Instances for RDS

Save 40-60% on database costs:

```bash
# Purchase through AWS Console
# Choose 1 or 3 year term
```

## Deployment Steps

### Prerequisites

1. **AWS Account** with appropriate permissions
2. **Terraform** installed (>= 1.0)
3. **AWS CLI** configured
4. **Domain name** (optional)

### Step 1: Configure Variables

Create `terraform.tfvars`:

```hcl
project_name = "my-app"
environment = "prod"
aws_region = "us-east-1"
domain_name = "myapp.com"

# Database
db_username = "dbadmin"
db_password = "secure-password-here"

# Cost Optimization
use_savings_plan = false
use_spot_instances = false

# Notifications
budget_notification_email = "admin@myapp.com"
```

### Step 2: Initialize Terraform

```bash
cd infrastructure/terraform
terraform init
```

### Step 3: Review Plan

```bash
terraform plan
```

### Step 4: Deploy Infrastructure

```bash
terraform apply
```

This will create:
- VPC with public/private subnets
- Cognito User Pool
- RDS PostgreSQL instance
- ElastiCache Redis cluster
- ECS Fargate cluster and service
- Application Load Balancer
- S3 buckets for uploads/backups
- CloudWatch logs and metrics

### Step 5: Build and Push Container

```bash
# Build Docker image
docker build -t my-app ./workspace/apps/next

# Tag for ECR
docker tag my-app:latest $ECR_REPOSITORY_URL:latest

# Login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_REPOSITORY_URL

# Push image
docker push $ECR_REPOSITORY_URL:latest
```

### Step 6: Update ECS Service

```bash
# Force new deployment
aws ecs update-service --cluster my-app-cluster --service my-app-service --force-new-deployment
```

## Environment Configuration

### Environment Variables

The following are automatically configured in ECS:

```env
# Database
DATABASE_URL=postgresql://user:pass@rds-endpoint:5432/dbname

# Redis
REDIS_URL=redis://elasticache-endpoint:6379

# Cognito
NEXT_PUBLIC_COGNITO_REGION=us-east-1
NEXT_PUBLIC_COGNITO_USER_POOL_ID=us-east-1_xxxxx
NEXT_PUBLIC_COGNITO_CLIENT_ID=xxxxxxxxxxxxx

# Application
NODE_ENV=production
NEXT_PUBLIC_APP_URL=https://myapp.com
```

## Monitoring and Scaling

### CloudWatch Dashboards

Automatically created dashboards monitor:
- Application performance
- Database metrics
- Cache hit rates
- Error rates
- Cost tracking

### Auto-Scaling Configuration

```hcl
# CPU-based scaling
target_cpu_utilization = 70

# Memory-based scaling  
target_memory_utilization = 80

# Min/Max instances
min_capacity = 2
max_capacity = 10
```

### Alerts

Configured alerts for:
- High CPU/Memory usage
- Database connection issues
- Application errors
- Budget thresholds

## Security Best Practices

### 1. Network Security

- Private subnets for application/database
- Security groups with minimal access
- VPC endpoints for AWS services
- NAT gateways for outbound traffic

### 2. Data Security

- Encryption at rest (RDS, S3, ElastiCache)
- Encryption in transit (TLS/SSL)
- Secrets in AWS Secrets Manager
- IAM roles with least privilege

### 3. Application Security

- Cognito MFA enabled
- API rate limiting
- WAF rules (optional)
- Regular security updates

## Backup and Recovery

### Automated Backups

- **RDS**: 7-day retention (configurable)
- **S3**: Versioning enabled
- **ElastiCache**: Daily snapshots (prod only)

### Manual Backup

```bash
# Database backup
aws rds create-db-snapshot --db-instance-identifier my-app-db --db-snapshot-identifier my-app-backup-$(date +%Y%m%d)

# S3 sync
aws s3 sync s3://my-app-uploads s3://my-app-backups/uploads/
```

### Disaster Recovery

1. **Multi-AZ RDS**: Automatic failover
2. **Cross-region backups**: S3 replication
3. **Infrastructure as Code**: Quick rebuild
4. **Blue-Green deployments**: Zero-downtime updates

## Troubleshooting

### Common Issues

#### ECS Task Not Starting

```bash
# Check task logs
aws ecs describe-tasks --cluster my-app-cluster --tasks [task-arn]

# View CloudWatch logs
aws logs tail /ecs/my-app --follow
```

#### Database Connection Issues

```bash
# Test connection from bastion
psql -h rds-endpoint -U dbadmin -d myapp

# Check security groups
aws ec2 describe-security-groups --group-ids sg-xxxxx
```

#### High Costs

```bash
# Review cost breakdown
aws ce get-cost-and-usage --time-period Start=2024-01-01,End=2024-01-31 --granularity DAILY --metrics "BlendedCost" --group-by Type=DIMENSION,Key=SERVICE

# Check for unused resources
aws ec2 describe-volumes --filters Name=status,Values=available
```

## Migration Guide

### From Docker Compose to ECS

1. Export environment variables
2. Create ECR repository
3. Push images to ECR
4. Update task definitions
5. Create ECS service
6. Update DNS records

### From Heroku

1. Export database
2. Import to RDS
3. Update environment variables
4. Deploy application
5. Update DNS

### Database Migration

```bash
# Export from old database
pg_dump old_database > backup.sql

# Import to RDS
psql -h rds-endpoint -U dbadmin -d new_database < backup.sql
```

## Cost Breakdown

### Monthly Costs (Typical Usage)

| Service | Dev | Staging | Production |
|---------|-----|---------|------------|
| ECS Fargate | \$18 | \$35 | \$70 |
| RDS PostgreSQL | \$15 | \$25 | \$50 |
| ElastiCache | \$13 | \$15 | \$30 |
| ALB | \$25 | \$25 | \$25 |
| S3 | \$5 | \$10 | \$20 |
| CloudWatch | \$5 | \$10 | \$15 |
| **Total** | **\$81** | **\$120** | **\$210** |

### With Optimizations

- **Savings Plan (1-year)**: -30%
- **Spot Instances (dev)**: -70%
- **Auto-stop (dev)**: -40%
- **Reserved RDS**: -40%

**Optimized Total**: \$40-150/month

## Next Steps

1. **Enable monitoring**: Set up CloudWatch dashboards
2. **Configure CI/CD**: Automate deployments
3. **Add CDN**: CloudFront for static assets
4. **Implement caching**: Reduce database load
5. **Review security**: Run AWS Security Hub

## Support Resources

- [AWS Documentation](https://docs.aws.amazon.com)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/)
- [Cost Optimization](https://aws.amazon.com/aws-cost-management/)
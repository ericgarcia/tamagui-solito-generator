# AWS Deployment Guide

This guide covers deploying your Tamagui-Solito application to AWS using ECS Fargate with Traefik load balancing.

## Architecture Overview

The AWS deployment uses:
- **ECS Fargate** for containerized application hosting
- **Traefik** as a modern load balancer with automatic SSL
- **RDS PostgreSQL** for the database
- **ElastiCache Redis** for caching and sessions
- **AWS Cognito** for authentication
- **Self-hosted Infisical** for secrets management
- **Route 53** for DNS management
- **CloudWatch** for monitoring and logging

## Prerequisites

1. AWS Account with appropriate permissions
2. AWS CLI installed and configured
3. Terraform installed (v1.0+)
4. Docker installed for building images
5. Domain name (can be on any registrar)

## Deployment Steps

### 1. Configure Your Project

Update your project configuration file:

```json
{
  "projectName": "my-app",
  "domain": "myapp.com",
  "deployment": {
    "type": "cloud",
    "cloud": {
      "provider": "aws",
      "region": "us-east-1",
      "infrastructure": "ecs-fargate"
    }
  }
}
```

### 2. Set Up AWS Credentials

```bash
# Configure AWS CLI
aws configure

# Verify credentials
aws sts get-caller-identity
```

### 3. Create Terraform Backend

```bash
# Create S3 bucket for Terraform state
aws s3 mb s3://my-app-terraform-state-$(date +%Y%m%d)

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket my-app-terraform-state-$(date +%Y%m%d) \
  --versioning-configuration Status=Enabled
```

### 4. Initialize Infrastructure

```bash
cd infrastructure
terraform init \
  -backend-config="bucket=my-app-terraform-state-$(date +%Y%m%d)" \
  -backend-config="key=terraform.tfstate" \
  -backend-config="region=us-east-1"
```

### 5. Configure Variables

Create `terraform.tfvars`:

```hcl
project_name = "my-app"
environment  = "production"
domain       = "myapp.com"
aws_region   = "us-east-1"

# Database
db_instance_class    = "db.t3.micro"
db_allocated_storage = 20

# ECS
ecs_instance_type = "t3.medium"
min_capacity      = 1
max_capacity      = 4

# Cache
cache_node_type = "cache.t3.micro"

# Infisical
infisical_enabled = true
```

### 6. Deploy Infrastructure

```bash
# Plan deployment
terraform plan

# Apply infrastructure
terraform apply
```

### 7. Build and Push Docker Images

```bash
# Get ECR login
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL

# Build and push app image
docker build -t my-app-app apps/next
docker tag my-app-app:latest $ECR_URL/my-app-app:latest
docker push $ECR_URL/my-app-app:latest

# Build and push API image
docker build -t my-app-api apps/api
docker tag my-app-api:latest $ECR_URL/my-app-api:latest
docker push $ECR_URL/my-app-api:latest
```

### 8. Update ECS Services

```bash
# Force new deployment
aws ecs update-service \
  --cluster my-app-cluster \
  --service my-app-app \
  --force-new-deployment

aws ecs update-service \
  --cluster my-app-cluster \
  --service my-app-api \
  --force-new-deployment
```

## Traefik Configuration

Traefik is automatically configured with:

### Automatic SSL Certificates
- Let's Encrypt integration
- Automatic renewal
- HTTP to HTTPS redirect

### Dynamic Service Discovery
- Automatic ECS service detection
- Health checks
- Load balancing

### Docker Labels for Routing

Services are configured with Docker labels:

```json
{
  "dockerLabels": {
    "traefik.enable": "true",
    "traefik.http.routers.app.rule": "Host(`myapp.com`)",
    "traefik.http.routers.app.entrypoints": "websecure",
    "traefik.http.routers.app.tls.certresolver": "letsencrypt",
    "traefik.http.services.app.loadbalancer.server.port": "3000"
  }
}
```

## DNS Configuration

### If Using Route 53:
DNS records are automatically created by Terraform.

### If Using External DNS (GoDaddy, Namecheap, etc.):

1. Get the NLB DNS name:
```bash
terraform output nlb_dns_name
```

2. Create these DNS records at your registrar:
- A record: `@` → ALIAS to NLB DNS
- A record: `*` → ALIAS to NLB DNS

Or if ALIAS not supported:
- CNAME: `www` → NLB DNS
- CNAME: `api` → NLB DNS
- CNAME: `app` → NLB DNS

## Monitoring

### CloudWatch Dashboards
Access via AWS Console → CloudWatch → Dashboards

### Traefik Dashboard
Available at: `https://traefik.yourdomain.com` (requires authentication setup)

### Application Logs
```bash
# View app logs
aws logs tail /ecs/my-app --follow --filter-pattern app

# View API logs
aws logs tail /ecs/my-app --follow --filter-pattern api

# View Traefik logs
aws logs tail /ecs/my-app/traefik --follow
```

## Cost Optimization

### Estimated Monthly Costs (us-east-1)

| Service | Configuration | Monthly Cost |
|---------|--------------|--------------|
| ECS Fargate | 2x 0.5 vCPU, 1GB RAM | \$18 |
| Traefik NLB | Network Load Balancer | \$20 |
| RDS PostgreSQL | db.t3.micro, 20GB | \$15 |
| ElastiCache Redis | cache.t3.micro | \$13 |
| Route 53 | Hosted zone + queries | \$1 |
| CloudWatch | Logs + basic metrics | \$5 |
| Data Transfer | ~100GB/month | \$9 |
| **Total** | | **\$81/month** |

### Cost Saving Tips

1. **Use Spot Instances** for non-critical workloads
2. **Enable auto-scaling** to scale down during low traffic
3. **Use Reserved Instances** for predictable workloads (save 30-50%)
4. **Implement caching** aggressively to reduce database load
5. **Use CloudFront CDN** for static assets

## Scaling

### Vertical Scaling
Update `terraform.tfvars`:
```hcl
ecs_instance_type = "t3.large"  # More CPU/memory
db_instance_class = "db.t3.small"  # Larger database
```

### Horizontal Scaling
```hcl
min_capacity = 2  # Minimum tasks
max_capacity = 10  # Maximum tasks
```

### Auto-scaling Policies
Configured automatically based on:
- CPU utilization (target: 70%)
- Memory utilization
- Request count

## Security

### Network Security
- VPC with public/private subnets
- Security groups with minimal access
- NAT gateways for private subnet internet access

### Application Security
- AWS Cognito for authentication
- Infisical for secrets management
- SSL/TLS everywhere via Traefik
- Container image scanning

### Compliance
- Encryption at rest (RDS, EFS)
- Encryption in transit (TLS)
- CloudTrail for audit logging
- Regular automated backups

## Troubleshooting

### Service Not Starting
```bash
# Check task status
aws ecs describe-tasks \
  --cluster my-app-cluster \
  --tasks $(aws ecs list-tasks --cluster my-app-cluster --service-name my-app-app --query 'taskArns[0]' --output text)

# Check CloudWatch logs
aws logs tail /ecs/my-app --follow
```

### Database Connection Issues
```bash
# Verify security groups
aws ec2 describe-security-groups --group-ids sg-xxx

# Test connection from ECS task
aws ecs execute-command \
  --cluster my-app-cluster \
  --task task-id \
  --container app \
  --interactive \
  --command "/bin/sh"
```

### Traefik Not Routing
```bash
# Check Traefik logs
aws logs tail /ecs/my-app/traefik --follow

# Verify ECS service discovery
aws servicediscovery list-services \
  --filters Name=NAMESPACE_ID,Values=ns-xxx
```

## Maintenance

### Database Backups
Automated daily backups with 7-day retention. Manual snapshots:
```bash
aws rds create-db-snapshot \
  --db-instance-identifier my-app-db \
  --db-snapshot-identifier my-app-db-manual-$(date +%Y%m%d)
```

### Updates and Patches
```bash
# Update infrastructure
cd infrastructure
terraform plan
terraform apply

# Update container images
./scripts/deploy.sh
```

### Disaster Recovery
1. Database: Restore from automated backup or snapshot
2. Application: Redeploy from ECR images
3. Infrastructure: Recreate from Terraform

## Support

For issues or questions:
- Check CloudWatch logs first
- Review Terraform output for resource IDs
- Consult AWS documentation
- Open an issue in the repository
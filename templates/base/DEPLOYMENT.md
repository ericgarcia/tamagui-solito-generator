# AppBaseCamp Deployment Guide

Following the Docker Deployment Methodology - Phase 1: Single EC2 + Docker Compose

## Current Architecture

```
                    Internet
                        |
                   Route 53 DNS
                        |
                    EC2 Instance
                        |
                    Traefik (SSL)
                   /    |    \
                App   API   Services
                 |     |       |
            PostgreSQL Redis  Monitoring
```

## Phase 1 Deployment (~$45/month)

### Prerequisites

1. AWS Account with appropriate permissions
2. Domain name (appbasecamp.com) with DNS control
3. Tools installed:
   - AWS CLI configured
   - Terraform v1.0+
   - Docker
   - SSH key pair

### Quick Deploy

```bash
# 1. Configure environment
cp .env.production.example .env.production
# Edit .env.production with your values

# 2. Deploy infrastructure and application
./deploy.sh

# Choose option 1 for full deployment
```

### Manual Deployment Steps

#### 1. Infrastructure Setup

```bash
cd infrastructure

# Initialize Terraform
terraform init \
  -backend-config="bucket=appbasecamp-terraform-state-20241231" \
  -backend-config="key=terraform.tfstate" \
  -backend-config="region=us-east-1"

# Review plan
terraform plan

# Deploy
terraform apply

# Note the EC2 IP address
EC2_IP=$(terraform output -raw ec2_public_ip)
```

#### 2. DNS Configuration

The Terraform creates Route 53 records automatically. DNS propagation takes 5-30 minutes.

#### 3. Application Deployment

```bash
# SSH to EC2
ssh -i ~/.ssh/id_rsa ubuntu@$EC2_IP

# Navigate to project
cd /home/ubuntu/appbasecamp

# Start services
docker-compose up -d

# Check status
docker-compose ps
```

#### 4. Verify Deployment

```bash
# Check services
curl https://appbasecamp.com
curl https://api.appbasecamp.com/health

# View logs
docker-compose logs -f app
```

## Service URLs

After deployment, access services at:

- **Application**: https://appbasecamp.com
- **API**: https://api.appbasecamp.com
- **Portainer**: https://portainer.appbasecamp.com (container management)
- **Grafana**: https://grafana.appbasecamp.com (monitoring)
- **Traefik**: https://traefik.appbasecamp.com (reverse proxy dashboard)
- **Database UI**: https://db.appbasecamp.com (development only)

## Monitoring & Maintenance

### View Logs

```bash
# All services
ssh ubuntu@$EC2_IP 'docker-compose logs -f'

# Specific service
ssh ubuntu@$EC2_IP 'docker-compose logs -f app'
```

### Update Application

```bash
# Quick update
./deploy.sh
# Choose option 4

# Or manually
ssh ubuntu@$EC2_IP
cd /home/ubuntu/appbasecamp
docker-compose pull
docker-compose up -d
```

### Backup Management

Automated daily backups to S3:
- PostgreSQL dumps
- Docker volumes
- 90-day retention

Manual backup:
```bash
ssh ubuntu@$EC2_IP '/home/ubuntu/backup.sh'
```

### Resource Monitoring

Check Grafana dashboards for:
- CPU usage (trigger: >70% for 1 hour)
- Memory usage (trigger: >80%)
- Disk usage (trigger: >80%)
- Database size (trigger: >10GB)
- Response times (trigger: >500ms p95)

## Scaling Triggers & Migration

### Phase 2: Add RDS (~$70/month)
**When**: Database > 10GB OR need point-in-time recovery

```bash
# 1. Provision RDS in Terraform
# 2. Migrate data
# 3. Update docker-compose.yml
# 4. Remove PostgreSQL container
```

### Phase 3: Multi-Instance (~$120/month)
**When**: CPU > 70% sustained OR need zero-downtime deploys

```bash
# 1. Add ALB in Terraform
# 2. Launch additional EC2 instances
# 3. Configure shared storage
# 4. Update deployment scripts
```

## Troubleshooting

### Container Won't Start
```bash
docker-compose logs [service-name]
docker-compose restart [service-name]
```

### SSL Certificate Issues
```bash
# Check Traefik logs
docker-compose logs traefik

# Restart Traefik
docker-compose restart traefik
```

### Database Connection Issues
```bash
# Check PostgreSQL
docker-compose exec postgres psql -U postgres -c "SELECT 1;"

# Check Redis
docker-compose exec redis redis-cli ping
```

### Disk Space Issues
```bash
# Check disk usage
df -h

# Clean Docker
docker system prune -a
```

## Security

### Credentials
- Store in `.env.production` (never commit)
- Use AWS SSM for production secrets (Phase 2+)
- Rotate passwords quarterly

### Network Security
- Security groups limit access
- SSL/TLS everywhere via Traefik
- SSH key-based access only

### Updates
```bash
# System updates
ssh ubuntu@$EC2_IP 'sudo apt update && sudo apt upgrade -y'

# Docker updates
ssh ubuntu@$EC2_IP 'sudo apt-get update && sudo apt-get upgrade docker-ce -y'
```

## Cost Optimization

Current monthly costs (us-east-1):
- EC2 t3.medium: ~$30
- EBS Storage (130GB): ~$13
- Data Transfer: ~$2
- Route 53: ~$1
- **Total: ~$46/month**

### Savings Options
- Reserved Instance: Save 30-40% with 1-year commitment
- Spot Instance: Save 70% for development environments
- Auto-stop: Schedule instance stops during off-hours

## Disaster Recovery

### Backup Recovery
```bash
# List backups
aws s3 ls s3://appbasecamp-backups/

# Restore database
aws s3 cp s3://appbasecamp-backups/postgres/backup.sql.gz .
gunzip backup.sql.gz
docker-compose exec -T postgres psql -U postgres < backup.sql
```

### Full Recovery
1. Redeploy infrastructure: `terraform apply`
2. Restore data from S3 backups
3. Update DNS if IP changed
4. Verify application functionality

## Support Commands

```bash
# SSH to server
ssh -i ~/.ssh/id_rsa ubuntu@$(cd infrastructure && terraform output -raw ec2_public_ip)

# View all container logs
docker-compose logs --tail=100 -f

# Restart all services
docker-compose restart

# Stop all services
docker-compose down

# Start all services
docker-compose up -d

# Update and restart a specific service
docker-compose pull app && docker-compose up -d app

# Check container resource usage
docker stats

# Database shell
docker-compose exec postgres psql -U postgres -d appbasecamp

# Redis CLI
docker-compose exec redis redis-cli
```

## Next Steps

1. ✅ Deploy infrastructure
2. ✅ Configure DNS
3. ✅ Deploy application
4. ⏳ Wait for SSL certificates (1-2 minutes)
5. 📊 Set up monitoring alerts
6. 🔐 Configure backups
7. 📈 Monitor scaling triggers
8. 🚀 Launch!
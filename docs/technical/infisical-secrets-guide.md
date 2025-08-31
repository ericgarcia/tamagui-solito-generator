# Infisical Secrets Management Guide

## Overview

This guide covers the integration of Infisical, an open-source, end-to-end encrypted secrets management platform, into your Tamagui + Solito application.

## Why Infisical?

### Advantages Over AWS Secrets Manager

1. **Open Source**: Full control and transparency
2. **Self-Hosted**: Keep secrets in your infrastructure
3. **End-to-End Encryption**: Client-side encryption before storage
4. **Better DX**: CLI tools, SDKs, and dashboard
5. **Version Control**: Secret versioning and rollback
6. **Audit Logs**: Complete audit trail
7. **Cost Effective**: No per-secret or per-API call charges
8. **Team Collaboration**: Built-in RBAC and environments

### Feature Comparison

| Feature | Infisical | AWS Secrets Manager |
|---------|-----------|-------------------|
| Self-hosted | ✅ | ❌ |
| E2E Encryption | ✅ | ❌ |
| Free Tier | Unlimited | 40 secrets |
| Audit Logs | ✅ Built-in | CloudTrail (extra) |
| Secret Versioning | ✅ | ✅ |
| CLI Tool | ✅ Advanced | ✅ Basic |
| Dashboard UI | ✅ | ✅ |
| Cost | Self-hosted free | \$0.40/secret/month |

## Architecture

### Components

```
┌─────────────────────────────────────────────────────────┐
│                     Application Layer                     │
├─────────────────────────────────────────────────────────┤
│                    Infisical SDK/CLI                     │
├─────────────────────────────────────────────────────────┤
│                   Infisical API Server                   │
├─────────────┬───────────────────┬──────────────────────┤
│  PostgreSQL │      Redis        │    Email Service     │
│   Database  │   Session Cache   │    (SES/SMTP)       │
└─────────────┴───────────────────┴──────────────────────┘
```

### Security Model

1. **Client-Side Encryption**: Secrets encrypted before leaving your machine
2. **Zero-Knowledge**: Infisical servers never see plaintext secrets
3. **Service Tokens**: Machine-to-machine authentication
4. **RBAC**: Role-based access control
5. **Audit Logging**: Every access logged

## Deployment Options

### 1. Docker Compose (Development)

```bash
# Start Infisical locally
docker-compose -f docker-compose.yml -f docker-compose-infisical.yml up -d

# Access at http://localhost:8080
```

### 2. AWS ECS Fargate (Production)

```bash
# Deploy with Terraform
terraform apply -var="enable_infisical=true"

# Access at https://secrets.yourdomain.com
```

### 3. Kubernetes (Alternative)

```bash
# Using Helm
helm repo add infisical https://infisical.com/helm-charts
helm install infisical infisical/infisical
```

## Initial Setup

### Step 1: Access Infisical

```bash
# Local development
open http://localhost:8080

# Production
open https://secrets.yourdomain.com
```

### Step 2: Create Admin Account

1. Navigate to signup page
2. Create admin account
3. Verify email (check Mailhog at http://localhost:8025 for dev)

### Step 3: Create Project

1. Click "New Project"
2. Name: Your project name
3. Create environments: development, staging, production

### Step 4: Generate Service Tokens

```bash
# For each environment
1. Go to Project Settings → Service Tokens
2. Create token with appropriate permissions
3. Save token securely
```

## CLI Usage

### Installation

```bash
# macOS
brew install infisical/get-cli/infisical

# Linux
curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.alpine.sh' | sudo -E bash

# Windows
scoop install infisical
```

### Authentication

```bash
# Login with user account
infisical login

# Or use service token
export INFISICAL_TOKEN="st.xxx..."
```

### Managing Secrets

```bash
# Set a secret
infisical secrets set DATABASE_URL="postgresql://..." --env=prod

# Get a secret
infisical secrets get DATABASE_URL --env=prod

# List all secrets
infisical secrets list --env=prod

# Delete a secret
infisical secrets delete API_KEY --env=prod

# Pull secrets to .env file
infisical pull --env=dev --path=/ > .env

# Push .env to Infisical
infisical push --env=dev --path=/
```

### Running Applications

```bash
# Run with injected secrets
infisical run -- npm run dev

# Run with specific environment
infisical run --env=prod -- npm start

# Docker run with secrets
infisical run -- docker-compose up
```

## SDK Integration

### Next.js Setup

```typescript
// lib/secrets.ts
import { loadSecretsToEnv, validateSecrets, REQUIRED_SECRETS } from '@/config/infisical';

// Load secrets on app start
export async function initializeSecrets() {
  // Load all secrets into process.env
  await loadSecretsToEnv('/');
  
  // Validate required secrets exist
  const valid = await validateSecrets(REQUIRED_SECRETS);
  
  if (!valid) {
    throw new Error('Missing required secrets');
  }
}

// app/layout.tsx or pages/_app.tsx
import { initializeSecrets } from '@/lib/secrets';

// Initialize before app starts
if (process.env.NODE_ENV === 'production') {
  await initializeSecrets();
}
```

### API Route Example

```typescript
// app/api/protected/route.ts
import { getSecret } from '@/config/infisical';

export async function GET() {
  // Get secret dynamically
  const apiKey = await getSecret('EXTERNAL_API_KEY', '/api-keys');
  
  if (!apiKey) {
    return Response.json({ error: 'API key not configured' }, { status: 500 });
  }
  
  // Use the secret
  const response = await fetch('https://api.example.com', {
    headers: {
      'Authorization': `Bearer ${apiKey}`
    }
  });
  
  return Response.json(await response.json());
}
```

### Environment Variables

```env
# .env.local
INFISICAL_CLIENT_ID=xxx
INFISICAL_CLIENT_SECRET=xxx
INFISICAL_PROJECT_ID=xxx
INFISICAL_ENVIRONMENT=development
INFISICAL_API_URL=http://localhost:8080
```

## Secret Organization

### Recommended Structure

```
/
├── /database
│   ├── DATABASE_URL
│   └── DATABASE_POOL_SIZE
├── /cache
│   ├── REDIS_URL
│   └── REDIS_PASSWORD
├── /auth
│   ├── NEXTAUTH_SECRET
│   ├── COGNITO_CLIENT_ID
│   └── COGNITO_CLIENT_SECRET
├── /aws
│   ├── AWS_ACCESS_KEY_ID
│   ├── AWS_SECRET_ACCESS_KEY
│   └── AWS_REGION
├── /api-keys
│   ├── STRIPE_SECRET_KEY
│   ├── SENDGRID_API_KEY
│   └── SENTRY_DSN
└── /email
    ├── SMTP_HOST
    ├── SMTP_PORT
    └── SMTP_PASSWORD
```

### Naming Conventions

- Use UPPER_SNAKE_CASE
- Prefix with service name (e.g., `STRIPE_SECRET_KEY`)
- Group related secrets in paths
- Use descriptive names

## Security Best Practices

### 1. Service Token Management

```bash
# Create limited scope tokens
- Read-only for applications
- Write access only for CI/CD
- Rotate tokens regularly
- Never commit tokens to git
```

### 2. Access Control

```yaml
# Example RBAC setup
roles:
  developer:
    - read: [development, staging]
    - write: [development]
  devops:
    - read: [all]
    - write: [all]
  application:
    - read: [production]
```

### 3. Audit Logging

```typescript
// Monitor secret access
import { getSecretAuditLogs } from '@/config/infisical';

const logs = await getSecretAuditLogs('DATABASE_URL', 100);
// Review for suspicious access
```

### 4. Encryption Keys

```bash
# Rotate encryption keys periodically
infisical secrets rotate-key --env=prod

# Backup encryption keys securely
# Store in separate secure location
```

## CI/CD Integration

### GitHub Actions

```yaml
name: Deploy
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Install Infisical CLI
        run: |
          curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.alpine.sh' | sudo -E bash
          sudo apt-get install infisical
      
      - name: Build with secrets
        env:
          INFISICAL_TOKEN: ${{ secrets.INFISICAL_TOKEN }}
        run: |
          infisical run --env=prod -- npm run build
      
      - name: Deploy
        env:
          INFISICAL_TOKEN: ${{ secrets.INFISICAL_TOKEN }}
        run: |
          infisical run --env=prod -- npm run deploy
```

### Docker Build

```dockerfile
# Multi-stage build with secrets
FROM node:18 AS builder

# Install Infisical CLI
RUN curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.alpine.sh' | bash
RUN apt-get update && apt-get install -y infisical

# Copy app
WORKDIR /app
COPY . .

# Build with secrets
ARG INFISICAL_TOKEN
ENV INFISICAL_TOKEN=$INFISICAL_TOKEN
RUN infisical run --env=prod -- npm run build

# Production image
FROM node:18-alpine
WORKDIR /app
COPY --from=builder /app/dist ./dist
CMD ["node", "dist/index.js"]
```

## Monitoring & Maintenance

### Health Checks

```bash
# Check Infisical status
curl https://secrets.yourdomain.com/api/status

# Database health
docker exec infisical-postgres pg_isready

# Redis health
docker exec infisical-redis redis-cli ping
```

### Backup Strategy

```bash
# Backup PostgreSQL
pg_dump -h localhost -U infisical -d infisical > infisical-backup.sql

# Backup to S3
aws s3 cp infisical-backup.sql s3://backups/infisical/$(date +%Y%m%d).sql

# Restore from backup
psql -h localhost -U infisical -d infisical < infisical-backup.sql
```

### Updates

```bash
# Docker update
docker pull infisical/infisical:latest
docker-compose restart infisical

# Terraform update
terraform apply -var="infisical_version=v1.2.3"
```

## Troubleshooting

### Common Issues

#### Connection Errors

```bash
# Check network connectivity
curl -v http://localhost:8080/api/status

# Verify service token
infisical secrets list --token=$INFISICAL_TOKEN

# Check logs
docker logs infisical
```

#### Secret Not Found

```bash
# Verify secret exists
infisical secrets get SECRET_NAME --env=dev --path=/

# Check environment and path
infisical secrets list --env=dev --path=/

# Verify permissions
infisical whoami
```

#### Performance Issues

```bash
# Check Redis connection
redis-cli -h localhost ping

# Monitor PostgreSQL
docker exec infisical-postgres psql -U infisical -c "SELECT * FROM pg_stat_activity;"

# Scale up if needed
docker-compose scale infisical=3
```

## Migration Guide

### From Environment Variables

```bash
# Export existing .env to Infisical
infisical push --env=dev --path=/

# Verify secrets imported
infisical secrets list --env=dev
```

### From AWS Secrets Manager

```bash
# Export from AWS
aws secretsmanager get-secret-value --secret-id prod/app | jq -r .SecretString > secrets.json

# Import to Infisical
cat secrets.json | jq -r 'to_entries[] | "\(.key)=\(.value)"' | while read secret; do
  key=$(echo $secret | cut -d= -f1)
  value=$(echo $secret | cut -d= -f2-)
  infisical secrets set "$key=$value" --env=prod
done
```

### From HashiCorp Vault

```bash
# Export from Vault
vault kv get -format=json secret/app | jq -r .data.data > secrets.json

# Import to Infisical (same as AWS)
```

## Cost Analysis

### Self-Hosted Costs

| Component | Monthly Cost |
|-----------|-------------|
| ECS Fargate (2 tasks) | \$35 |
| RDS PostgreSQL (db.t3.micro) | \$15 |
| ElastiCache Redis | \$13 |
| ALB | Shared with main app |
| **Total** | **\$63** |

### Comparison with AWS Secrets Manager

| Secrets Count | Infisical (Self-hosted) | AWS Secrets Manager |
|--------------|------------------------|-------------------|
| 50 | \$63 | \$20 |
| 100 | \$63 | \$40 |
| 500 | \$63 | \$200 |
| 1000 | \$63 | \$400 |

**Break-even point**: ~150 secrets

## Best Practices Summary

1. **Use service tokens** for applications, not user credentials
2. **Organize secrets** into logical paths
3. **Rotate secrets** regularly
4. **Monitor access** through audit logs
5. **Backup database** regularly
6. **Use E2E encryption** for sensitive data
7. **Implement RBAC** for team access
8. **Version control** your Infisical configuration
9. **Test disaster recovery** procedures
10. **Keep Infisical updated** for security patches

## Resources

- [Infisical Documentation](https://infisical.com/docs)
- [Infisical GitHub](https://github.com/Infisical/infisical)
- [SDK Documentation](https://infisical.com/docs/sdks/overview)
- [CLI Reference](https://infisical.com/docs/cli/overview)
- [API Reference](https://infisical.com/docs/api-reference/overview)
#!/bin/bash

# Log everything
exec > >(tee /var/log/user-data.log)
exec 2>&1

# Variables from Terraform
PROJECT_NAME="${project_name}"
DOMAIN="${domain}"
AWS_REGION="${aws_region}"

# Update system
apt-get update
apt-get upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh
usermod -aG docker ubuntu

# Install Docker Compose
curl -L "https://github.com/docker/compose/releases/download/v2.23.0/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Install AWS CLI
apt-get install -y awscli

# Mount data volume
mkfs -t ext4 /dev/xvdf
mkdir -p /data
mount /dev/xvdf /data
echo "/dev/xvdf /data ext4 defaults,nofail 0 2" >> /etc/fstab

# Create Docker data directory
mkdir -p /data/docker
mkdir -p /data/postgres
mkdir -p /data/redis
mkdir -p /data/portainer
mkdir -p /data/traefik
mkdir -p /data/prometheus
mkdir -p /data/grafana
mkdir -p /data/loki

# Set permissions
chown -R ubuntu:ubuntu /data

# Configure Docker to use data volume
cat > /etc/docker/daemon.json <<EOF
{
  "data-root": "/data/docker",
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
EOF

systemctl restart docker

# Create project directory
mkdir -p /home/ubuntu/$PROJECT_NAME
cd /home/ubuntu/$PROJECT_NAME

# Create .env file
cat > .env <<EOF
PROJECT_NAME=$PROJECT_NAME
DOMAIN=$DOMAIN
AWS_REGION=$AWS_REGION
NODE_ENV=production
EOF

# Create docker-compose.yml placeholder
cat > docker-compose.yml <<EOF
# Docker Compose configuration will be deployed via Portainer
version: '3.8'
services:
  placeholder:
    image: nginx:alpine
    ports:
      - "8080:80"
EOF

# Start placeholder service
docker-compose up -d

# Create backup script
cat > /home/ubuntu/backup.sh <<'SCRIPT'
#!/bin/bash
BACKUP_DIR="/data/backups"
S3_BUCKET="s3://$PROJECT_NAME-backups-$(aws sts get-caller-identity --query Account --output text)"
DATE=$(date +%Y%m%d-%H%M%S)

# Create backup directory
mkdir -p $BACKUP_DIR

# Backup PostgreSQL
docker exec postgres pg_dumpall -U postgres | gzip > $BACKUP_DIR/postgres-$DATE.sql.gz

# Backup volumes
tar czf $BACKUP_DIR/volumes-$DATE.tar.gz /data/postgres /data/redis

# Upload to S3
aws s3 cp $BACKUP_DIR/postgres-$DATE.sql.gz $S3_BUCKET/postgres/
aws s3 cp $BACKUP_DIR/volumes-$DATE.tar.gz $S3_BUCKET/volumes/

# Clean up old local backups (keep 7 days)
find $BACKUP_DIR -type f -mtime +7 -delete
SCRIPT

chmod +x /home/ubuntu/backup.sh

# Add backup cron job
echo "0 2 * * * /home/ubuntu/backup.sh" | crontab -u ubuntu -

# Set ownership
chown -R ubuntu:ubuntu /home/ubuntu/$PROJECT_NAME

echo "User data script completed successfully!"
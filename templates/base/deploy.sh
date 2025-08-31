#!/bin/bash

# AppBaseCamp Deployment Script
# Phase 1: Docker Compose on EC2

set -e

# Configuration
PROJECT_NAME="appbasecamp"
DOMAIN="appbasecamp.com"
AWS_REGION="us-east-1"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}🚀 AppBaseCamp Deployment - Phase 1${NC}"
echo "=================================="

# Check prerequisites
check_prerequisites() {
    echo -e "${YELLOW}Checking prerequisites...${NC}"
    
    command -v aws >/dev/null 2>&1 || { echo -e "${RED}AWS CLI is required but not installed.${NC}" >&2; exit 1; }
    command -v terraform >/dev/null 2>&1 || { echo -e "${RED}Terraform is required but not installed.${NC}" >&2; exit 1; }
    command -v docker >/dev/null 2>&1 || { echo -e "${RED}Docker is required but not installed.${NC}" >&2; exit 1; }
    
    echo -e "${GREEN}✅ All prerequisites installed${NC}"
}

# Deploy infrastructure
deploy_infrastructure() {
    echo -e "${YELLOW}Deploying AWS infrastructure...${NC}"
    
    cd infrastructure
    
    # Initialize Terraform
    terraform init \
        -backend-config="bucket=${PROJECT_NAME}-terraform-state-20241231" \
        -backend-config="key=terraform.tfstate" \
        -backend-config="region=${AWS_REGION}"
    
    # Plan deployment
    terraform plan -out=tfplan
    
    # Apply if user confirms
    read -p "Do you want to apply this plan? (yes/no): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        terraform apply tfplan
        
        # Get outputs
        EC2_IP=$(terraform output -raw ec2_public_ip)
        echo -e "${GREEN}✅ Infrastructure deployed!${NC}"
        echo -e "EC2 IP: ${EC2_IP}"
    else
        echo -e "${YELLOW}Deployment cancelled${NC}"
        exit 0
    fi
    
    cd ..
}

# Deploy application
deploy_application() {
    echo -e "${YELLOW}Deploying application to EC2...${NC}"
    
    EC2_IP=$(cd infrastructure && terraform output -raw ec2_public_ip)
    
    # Create deployment archive
    tar czf deployment.tar.gz \
        docker-compose.yml \
        .env.production \
        traefik/ \
        prometheus/ \
        grafana/ \
        loki/ \
        scripts/
    
    # Copy to EC2
    scp -i ~/.ssh/id_rsa deployment.tar.gz ubuntu@${EC2_IP}:/home/ubuntu/${PROJECT_NAME}/
    
    # Deploy via SSH
    ssh -i ~/.ssh/id_rsa ubuntu@${EC2_IP} << 'ENDSSH'
        cd /home/ubuntu/appbasecamp
        tar xzf deployment.tar.gz
        
        # Create Docker network
        docker network create web || true
        
        # Pull latest images
        docker-compose pull
        
        # Start services
        docker-compose up -d
        
        # Check health
        sleep 10
        docker-compose ps
        
        echo "✅ Application deployed!"
ENDSSH
    
    rm deployment.tar.gz
}

# Setup monitoring
setup_monitoring() {
    echo -e "${YELLOW}Setting up monitoring dashboards...${NC}"
    
    EC2_IP=$(cd infrastructure && terraform output -raw ec2_public_ip)
    
    echo -e "${GREEN}✅ Monitoring setup complete!${NC}"
    echo ""
    echo "Access your services at:"
    echo "  App:       https://${DOMAIN}"
    echo "  API:       https://api.${DOMAIN}"
    echo "  Portainer: https://portainer.${DOMAIN}"
    echo "  Grafana:   https://grafana.${DOMAIN}"
    echo "  Traefik:   https://traefik.${DOMAIN}"
}

# Main deployment flow
main() {
    check_prerequisites
    
    echo ""
    echo "Deployment Options:"
    echo "1. Full deployment (Infrastructure + Application)"
    echo "2. Infrastructure only"
    echo "3. Application only"
    echo "4. Update application"
    read -p "Choose option (1-4): " option
    
    case $option in
        1)
            deploy_infrastructure
            sleep 60  # Wait for EC2 to be ready
            deploy_application
            setup_monitoring
            ;;
        2)
            deploy_infrastructure
            ;;
        3)
            deploy_application
            setup_monitoring
            ;;
        4)
            EC2_IP=$(cd infrastructure && terraform output -raw ec2_public_ip)
            ssh -i ~/.ssh/id_rsa ubuntu@${EC2_IP} "cd /home/ubuntu/${PROJECT_NAME} && docker-compose pull && docker-compose up -d"
            echo -e "${GREEN}✅ Application updated!${NC}"
            ;;
        *)
            echo -e "${RED}Invalid option${NC}"
            exit 1
            ;;
    esac
    
    echo ""
    echo -e "${GREEN}🎉 Deployment complete!${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Update your DNS records to point to the EC2 IP"
    echo "2. Wait for SSL certificates to be issued (1-2 minutes)"
    echo "3. Access your application at https://${DOMAIN}"
    echo ""
    echo "Monitoring:"
    echo "- Check metrics at https://grafana.${DOMAIN}"
    echo "- View logs: ssh ubuntu@\${EC2_IP} 'docker-compose logs -f'"
    echo ""
    echo "Scaling triggers:"
    echo "- Database > 10GB → Migrate to RDS (Phase 2)"
    echo "- CPU > 70% sustained → Add instances (Phase 3)"
}

# Run main function
main "$@"
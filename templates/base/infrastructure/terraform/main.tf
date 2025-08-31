terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  
  backend "s3" {
    bucket = "{{projectName}}-terraform-state"
    key    = "infrastructure/terraform.tfstate"
    region = "us-east-1"
  }
}

provider "aws" {
  region = var.aws_region
}

# Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "{{projectName}}"
}

variable "domain_name" {
  description = "Domain name for the application"
  type        = string
  default     = "{{domain}}"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.large"
}

variable "enable_code_server" {
  description = "Enable VS Code server"
  type        = bool
  default     = true
}

variable "enable_tailscale" {
  description = "Enable Tailscale for iOS builds"
  type        = bool
  default     = false
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"
  
  project_name = var.project_name
  region       = var.aws_region
}

# Security Groups Module
module "security" {
  source = "./modules/security"
  
  project_name = var.project_name
  vpc_id       = module.vpc.vpc_id
}

# EC2 Instance Module
module "ec2" {
  source = "./modules/ec2"
  
  project_name          = var.project_name
  instance_type         = var.instance_type
  subnet_id            = module.vpc.public_subnet_id
  security_group_id    = module.security.app_security_group_id
  key_pair_name        = module.security.key_pair_name
  user_data            = templatefile("${path.module}/scripts/user-data.sh", {
    project_name       = var.project_name
    domain_name        = var.domain_name
    enable_code_server = var.enable_code_server
    enable_tailscale   = var.enable_tailscale
  })
}

# S3 Buckets Module
module "s3" {
  source = "./modules/s3"
  
  project_name = var.project_name
}

# Route53 Module (if domain provided)
module "route53" {
  count  = var.domain_name != "" ? 1 : 0
  source = "./modules/route53"
  
  domain_name = var.domain_name
  ec2_public_ip = module.ec2.public_ip
}

# RDS Module (Phase 2 - initially commented out)
# module "rds" {
#   source = "./modules/rds"
#   
#   project_name      = var.project_name
#   subnet_ids        = module.vpc.private_subnet_ids
#   security_group_id = module.security.db_security_group_id
#   instance_class    = "db.t3.micro"
#   allocated_storage = 20
# }

# Outputs
output "ec2_public_ip" {
  description = "Public IP of EC2 instance"
  value       = module.ec2.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS of EC2 instance"
  value       = module.ec2.public_dns
}

output "s3_backup_bucket" {
  description = "S3 bucket for backups"
  value       = module.s3.backup_bucket_name
}

output "ssh_command" {
  description = "SSH command to connect to instance"
  value       = "ssh -i ${var.project_name}.pem ubuntu@${module.ec2.public_ip}"
}

output "application_urls" {
  description = "Application URLs"
  value = {
    web         = var.domain_name != "" ? "https://${var.domain_name}" : "http://${module.ec2.public_ip}"
    code_server = var.enable_code_server ? "https://code.${var.domain_name}" : null
    portainer   = "https://portainer.${var.domain_name}"
    grafana     = "https://grafana.${var.domain_name}"
  }
}
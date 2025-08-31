# Docker Deployment Phase 1 Variables

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "domain" {
  description = "Domain name for the application"
  type        = string
}

# EC2 Instance Variables
variable "instance_type" {
  description = "EC2 instance type for Docker host"
  type        = string
  default     = "t3.medium"  # Good for Phase 1: 2 vCPU, 4GB RAM
}

variable "root_volume_size" {
  description = "Size of root EBS volume in GB"
  type        = number
  default     = 30
}

variable "data_volume_size" {
  description = "Size of data EBS volume in GB for Docker volumes"
  type        = number
  default     = 100
}

# Application Variables
variable "app_port" {
  description = "Application port"
  type        = number
  default     = 3000
}

variable "api_port" {
  description = "API port"
  type        = number
  default     = 3001
}

# Phase 2+ Variables (commented out for Phase 1)
# Uncomment these when migrating to Phase 2

# variable "db_instance_class" {
#   description = "RDS instance class (Phase 2)"
#   type        = string
#   default     = "db.t3.micro"
# }

# variable "db_allocated_storage" {
#   description = "RDS allocated storage in GB (Phase 2)"
#   type        = number
#   default     = 20
# }

# variable "cache_node_type" {
#   description = "ElastiCache node type (Phase 3)"
#   type        = string
#   default     = "cache.t3.micro"
# }
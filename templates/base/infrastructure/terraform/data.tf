# Data Sources

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_route53_zone" "main" {
  name = var.domain
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}
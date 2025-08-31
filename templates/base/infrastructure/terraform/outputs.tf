# Phase 1 Docker Deployment Outputs

output "ec2_public_ip" {
  description = "Public IP of EC2 Docker host"
  value       = aws_eip.docker_host.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS of EC2 Docker host"
  value       = aws_instance.docker_host.public_dns
}

output "ssh_command" {
  description = "SSH command to connect to Docker host"
  value       = "ssh -i ~/.ssh/id_rsa ubuntu@${aws_eip.docker_host.public_ip}"
}

output "app_url" {
  description = "Application URL"
  value       = "https://${var.domain}"
}

output "api_url" {
  description = "API URL"
  value       = "https://api.${var.domain}"
}

output "portainer_url" {
  description = "Portainer management URL"
  value       = "https://portainer.${var.domain}"
}

output "grafana_url" {
  description = "Grafana monitoring URL"
  value       = "https://grafana.${var.domain}"
}

output "traefik_dashboard_url" {
  description = "Traefik dashboard URL (requires authentication)"
  value       = "https://traefik.${var.domain}"
}

output "s3_backup_bucket" {
  description = "S3 bucket for backups"
  value       = aws_s3_bucket.backups.id
}

output "deployment_phase" {
  description = "Current deployment phase"
  value       = "Phase 1: Single EC2 + Docker Compose"
}

output "monthly_cost_estimate" {
  description = "Estimated monthly AWS costs"
  value       = "$45-50 (t3.medium EC2 + 130GB storage + backups)"
}

output "scaling_next_steps" {
  description = "Next scaling trigger points"
  value       = {
    phase_2_trigger = "Database > 10GB or need point-in-time recovery"
    phase_2_action  = "Migrate PostgreSQL to RDS"
    phase_3_trigger = "CPU > 70% sustained or need zero-downtime deploys"
    phase_3_action  = "Add ALB and multi-instance setup"
  }
}
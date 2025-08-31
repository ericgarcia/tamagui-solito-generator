# Self-Hosted Infisical Secrets Management Platform

# ================================
# Infisical Configuration
# ================================

variable "enable_infisical" {
  description = "Enable self-hosted Infisical for secrets management"
  type        = bool
  default     = true
}

variable "infisical_version" {
  description = "Infisical version to deploy"
  type        = string
  default     = "latest"
}

# ================================
# RDS for Infisical (Separate from App DB)
# ================================

resource "aws_db_instance" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  identifier     = "${var.project_name}-${var.environment}-infisical-db"
  engine         = "postgres"
  engine_version = "15.4"
  instance_class = var.environment == "prod" ? "db.t3.small" : "db.t3.micro"
  
  allocated_storage     = 20
  max_allocated_storage = 50
  storage_encrypted     = true
  storage_type         = "gp3"
  
  db_name  = "infisical"
  username = "infisical_admin"
  password = random_password.infisical_db_password.result
  
  vpc_security_group_ids = [aws_security_group.infisical_rds[0].id]
  db_subnet_group_name   = aws_db_subnet_group.main.name
  
  backup_retention_period = 7
  backup_window          = "04:00-05:00"
  maintenance_window     = "sun:05:00-sun:06:00"
  
  skip_final_snapshot       = var.environment != "prod"
  final_snapshot_identifier = "${var.project_name}-infisical-final-${formatdate("YYYY-MM-DD", timestamp())}"
  deletion_protection       = var.environment == "prod"
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

resource "random_password" "infisical_db_password" {
  length  = 32
  special = true
}

# ================================
# Redis for Infisical Sessions
# ================================

resource "aws_elasticache_cluster" "infisical_redis" {
  count = var.enable_infisical ? 1 : 0
  
  cluster_id           = "${var.project_name}-${var.environment}-infisical-redis"
  engine              = "redis"
  node_type           = "cache.t3.micro"
  num_cache_nodes     = 1
  parameter_group_name = "default.redis7"
  port                = 6379
  
  subnet_group_name  = aws_elasticache_subnet_group.main.name
  security_group_ids = [aws_security_group.infisical_redis[0].id]
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# ================================
# ECS Task Definition for Infisical
# ================================

resource "aws_ecs_task_definition" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  family                   = "${var.project_name}-infisical"
  network_mode            = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                     = var.environment == "prod" ? "1024" : "512"
  memory                  = var.environment == "prod" ? "2048" : "1024"
  execution_role_arn      = aws_iam_role.ecs_execution.arn
  task_role_arn          = aws_iam_role.infisical_task[0].arn
  
  container_definitions = jsonencode([
    {
      name  = "infisical"
      image = "infisical/infisical:${var.infisical_version}"
      
      portMappings = [
        {
          containerPort = 8080
          protocol      = "tcp"
        }
      ]
      
      environment = [
        {
          name  = "NODE_ENV"
          value = var.environment == "prod" ? "production" : "development"
        },
        {
          name  = "SITE_URL"
          value = "https://secrets.${var.domain_name}"
        },
        {
          name  = "TELEMETRY_ENABLED"
          value = "false"
        },
        {
          name  = "POSTGRES_DB"
          value = "infisical"
        },
        {
          name  = "REDIS_URL"
          value = "redis://${aws_elasticache_cluster.infisical_redis[0].cache_nodes[0].address}:6379"
        },
        {
          name  = "SMTP_HOST"
          value = "email-smtp.${var.aws_region}.amazonaws.com"
        },
        {
          name  = "SMTP_PORT"
          value = "587"
        },
        {
          name  = "SMTP_SECURE"
          value = "false"
        },
        {
          name  = "EMAIL_FROM"
          value = "noreply@${var.domain_name}"
        }
      ]
      
      secrets = [
        {
          name      = "POSTGRES_URL"
          valueFrom = aws_secretsmanager_secret.infisical_db_url[0].arn
        },
        {
          name      = "ENCRYPTION_KEY"
          valueFrom = aws_secretsmanager_secret.infisical_encryption_key[0].arn
        },
        {
          name      = "JWT_SIGNUP_SECRET"
          valueFrom = aws_secretsmanager_secret.infisical_jwt_signup[0].arn
        },
        {
          name      = "JWT_REFRESH_SECRET"
          valueFrom = aws_secretsmanager_secret.infisical_jwt_refresh[0].arn
        },
        {
          name      = "JWT_AUTH_SECRET"
          valueFrom = aws_secretsmanager_secret.infisical_jwt_auth[0].arn
        },
        {
          name      = "JWT_SERVICE_SECRET"
          valueFrom = aws_secretsmanager_secret.infisical_jwt_service[0].arn
        },
        {
          name      = "SMTP_USERNAME"
          valueFrom = aws_secretsmanager_secret.ses_smtp_credentials[0].arn
        },
        {
          name      = "SMTP_PASSWORD"
          valueFrom = aws_secretsmanager_secret.ses_smtp_credentials[0].arn
        }
      ]
      
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.infisical[0].name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "infisical"
        }
      }
      
      healthCheck = {
        command     = ["CMD-SHELL", "curl -f http://localhost:8080/api/status || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
    }
  ])
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# ================================
# ECS Service for Infisical
# ================================

resource "aws_ecs_service" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  name            = "${var.project_name}-infisical-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.infisical[0].arn
  desired_count   = var.environment == "prod" ? 2 : 1
  launch_type     = "FARGATE"
  
  network_configuration {
    subnets         = module.vpc.private_subnet_ids
    security_groups = [aws_security_group.infisical_ecs[0].id]
  }
  
  load_balancer {
    target_group_arn = aws_lb_target_group.infisical[0].arn
    container_name   = "infisical"
    container_port   = 8080
  }
  
  depends_on = [aws_lb_listener.https]
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# ================================
# ALB Target Group for Infisical
# ================================

resource "aws_lb_target_group" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  name        = "${var.project_name}-infisical-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = module.vpc.vpc_id
  target_type = "ip"
  
  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/api/status"
    matcher             = "200"
  }
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# ================================
# ALB Listener Rule for Infisical
# ================================

resource "aws_lb_listener_rule" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  listener_arn = aws_lb_listener.https.arn
  priority     = 100
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.infisical[0].arn
  }
  
  condition {
    host_header {
      values = ["secrets.${var.domain_name}"]
    }
  }
}

# ================================
# Security Groups for Infisical
# ================================

resource "aws_security_group" "infisical_ecs" {
  count = var.enable_infisical ? 1 : 0
  
  name        = "${var.project_name}-${var.environment}-infisical-ecs-sg"
  description = "Security group for Infisical ECS tasks"
  vpc_id      = module.vpc.vpc_id
  
  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
    description     = "Allow traffic from ALB"
  }
  
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }
  
  tags = {
    Name        = "${var.project_name}-infisical-ecs-sg"
    Environment = var.environment
    Component   = "Infisical"
  }
}

resource "aws_security_group" "infisical_rds" {
  count = var.enable_infisical ? 1 : 0
  
  name        = "${var.project_name}-${var.environment}-infisical-rds-sg"
  description = "Security group for Infisical RDS database"
  vpc_id      = module.vpc.vpc_id
  
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.infisical_ecs[0].id]
    description     = "PostgreSQL from Infisical ECS"
  }
  
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  tags = {
    Name        = "${var.project_name}-infisical-rds-sg"
    Environment = var.environment
    Component   = "Infisical"
  }
}

resource "aws_security_group" "infisical_redis" {
  count = var.enable_infisical ? 1 : 0
  
  name        = "${var.project_name}-${var.environment}-infisical-redis-sg"
  description = "Security group for Infisical Redis"
  vpc_id      = module.vpc.vpc_id
  
  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.infisical_ecs[0].id]
    description     = "Redis from Infisical ECS"
  }
  
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  tags = {
    Name        = "${var.project_name}-infisical-redis-sg"
    Environment = var.environment
    Component   = "Infisical"
  }
}

# ================================
# IAM Role for Infisical Task
# ================================

resource "aws_iam_role" "infisical_task" {
  count = var.enable_infisical ? 1 : 0
  
  name = "${var.project_name}-${var.environment}-infisical-task-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# Policy for SES email sending
resource "aws_iam_role_policy" "infisical_ses" {
  count = var.enable_infisical ? 1 : 0
  
  name = "${var.project_name}-infisical-ses"
  role = aws_iam_role.infisical_task[0].id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ses:SendEmail",
          "ses:SendRawEmail"
        ]
        Resource = "*"
      }
    ]
  })
}

# ================================
# Secrets for Infisical
# ================================

resource "aws_secretsmanager_secret" "infisical_db_url" {
  count = var.enable_infisical ? 1 : 0
  
  name = "${var.project_name}-${var.environment}-infisical-db-url"
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

resource "aws_secretsmanager_secret_version" "infisical_db_url" {
  count = var.enable_infisical ? 1 : 0
  
  secret_id = aws_secretsmanager_secret.infisical_db_url[0].id
  secret_string = "postgresql://infisical_admin:${random_password.infisical_db_password.result}@${aws_db_instance.infisical[0].endpoint}/infisical"
}

# Generate encryption keys
resource "random_password" "infisical_encryption_key" {
  length  = 32
  special = false
}

resource "random_password" "infisical_jwt_signup" {
  length  = 64
  special = false
}

resource "random_password" "infisical_jwt_refresh" {
  length  = 64
  special = false
}

resource "random_password" "infisical_jwt_auth" {
  length  = 64
  special = false
}

resource "random_password" "infisical_jwt_service" {
  length  = 64
  special = false
}

# Store encryption keys
resource "aws_secretsmanager_secret" "infisical_encryption_key" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-infisical-encryption-key"
}

resource "aws_secretsmanager_secret_version" "infisical_encryption_key" {
  count     = var.enable_infisical ? 1 : 0
  secret_id = aws_secretsmanager_secret.infisical_encryption_key[0].id
  secret_string = random_password.infisical_encryption_key.result
}

resource "aws_secretsmanager_secret" "infisical_jwt_signup" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-infisical-jwt-signup"
}

resource "aws_secretsmanager_secret_version" "infisical_jwt_signup" {
  count     = var.enable_infisical ? 1 : 0
  secret_id = aws_secretsmanager_secret.infisical_jwt_signup[0].id
  secret_string = random_password.infisical_jwt_signup.result
}

resource "aws_secretsmanager_secret" "infisical_jwt_refresh" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-infisical-jwt-refresh"
}

resource "aws_secretsmanager_secret_version" "infisical_jwt_refresh" {
  count     = var.enable_infisical ? 1 : 0
  secret_id = aws_secretsmanager_secret.infisical_jwt_refresh[0].id
  secret_string = random_password.infisical_jwt_refresh.result
}

resource "aws_secretsmanager_secret" "infisical_jwt_auth" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-infisical-jwt-auth"
}

resource "aws_secretsmanager_secret_version" "infisical_jwt_auth" {
  count     = var.enable_infisical ? 1 : 0
  secret_id = aws_secretsmanager_secret.infisical_jwt_auth[0].id
  secret_string = random_password.infisical_jwt_auth.result
}

resource "aws_secretsmanager_secret" "infisical_jwt_service" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-infisical-jwt-service"
}

resource "aws_secretsmanager_secret_version" "infisical_jwt_service" {
  count     = var.enable_infisical ? 1 : 0
  secret_id = aws_secretsmanager_secret.infisical_jwt_service[0].id
  secret_string = random_password.infisical_jwt_service.result
}

# ================================
# CloudWatch Logs for Infisical
# ================================

resource "aws_cloudwatch_log_group" "infisical" {
  count = var.enable_infisical ? 1 : 0
  
  name              = "/ecs/${var.project_name}/infisical"
  retention_in_days = var.environment == "prod" ? 30 : 7
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Component   = "Infisical"
  }
}

# ================================
# SES for Email (Infisical notifications)
# ================================

resource "aws_ses_domain_identity" "main" {
  count  = var.enable_infisical ? 1 : 0
  domain = var.domain_name
}

resource "aws_ses_domain_dkim" "main" {
  count  = var.enable_infisical ? 1 : 0
  domain = aws_ses_domain_identity.main[0].domain
}

resource "aws_secretsmanager_secret" "ses_smtp_credentials" {
  count = var.enable_infisical ? 1 : 0
  name  = "${var.project_name}-${var.environment}-ses-smtp"
}

# ================================
# Route53 Records for Infisical
# ================================

resource "aws_route53_record" "infisical" {
  count = var.enable_infisical && var.domain_name != "" ? 1 : 0
  
  zone_id = data.aws_route53_zone.main[0].zone_id
  name    = "secrets.${var.domain_name}"
  type    = "A"
  
  alias {
    name                   = aws_lb.main.dns_name
    zone_id                = aws_lb.main.zone_id
    evaluate_target_health = true
  }
}

# ================================
# Outputs for Infisical
# ================================

output "infisical_url" {
  description = "URL for Infisical secrets management"
  value       = var.enable_infisical ? "https://secrets.${var.domain_name}" : null
}

output "infisical_setup_instructions" {
  description = "Instructions for setting up Infisical"
  value = var.enable_infisical ? {
    step1 = "Access Infisical at https://secrets.${var.domain_name}"
    step2 = "Create an admin account on first access"
    step3 = "Create a project for your application"
    step4 = "Generate service tokens for your environments"
    step5 = "Install Infisical CLI: curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.alpine.sh' | sudo -E bash"
    step6 = "Login: infisical login"
    step7 = "Pull secrets: infisical pull --env=prod --path=/"
  } : null
}
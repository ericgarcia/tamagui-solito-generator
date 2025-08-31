# Cost Optimization Configuration for AWS Infrastructure

# ================================
# AWS Budgets
# ================================

resource "aws_budgets_budget" "monthly" {
  name              = "${var.project_name}-${var.environment}-monthly-budget"
  budget_type       = "COST"
  limit_amount      = var.environment == "prod" ? "150" : "50"
  limit_unit        = "USD"
  time_unit         = "MONTHLY"
  time_period_start = formatdate("YYYY-MM-DD_hh:mm", timestamp())
  
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                 = 80
    threshold_type           = "PERCENTAGE"
    notification_type        = "ACTUAL"
    subscriber_email_addresses = [var.budget_notification_email]
  }
  
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                 = 100
    threshold_type           = "PERCENTAGE"
    notification_type        = "ACTUAL"
    subscriber_email_addresses = [var.budget_notification_email]
  }
  
  cost_types {
    include_credit             = false
    include_discount          = true
    include_other_subscription = true
    include_recurring         = true
    include_refund           = false
    include_subscription     = true
    include_support          = true
    include_tax              = true
    include_upfront          = true
    use_blended              = false
  }
}

# ================================
# Cost Allocation Tags
# ================================

resource "aws_ce_cost_allocation_tag" "environment" {
  tag_key = "Environment"
  status  = "Active"
}

resource "aws_ce_cost_allocation_tag" "project" {
  tag_key = "Project"
  status  = "Active"
}

# ================================
# Spot Instance Configuration (for Development)
# ================================

resource "aws_spot_fleet_request" "dev_compute" {
  count = var.use_spot_instances && var.environment != "prod" ? 1 : 0
  
  iam_fleet_role                      = aws_iam_role.spot_fleet[0].arn
  target_capacity                     = 2
  valid_until                        = timeadd(timestamp(), "8760h") # 1 year
  terminate_instances_with_expiration = true
  
  launch_specification {
    instance_type            = "t3.medium"
    ami                     = data.aws_ami.amazon_linux_2.id
    key_name                = var.key_pair_name
    vpc_security_group_ids  = [aws_security_group.ecs.id]
    subnet_id              = module.vpc.private_subnet_ids[0]
    
    user_data = base64encode(templatefile("${path.module}/scripts/ecs-user-data.sh", {
      cluster_name = aws_ecs_cluster.main.name
    }))
    
    tags = {
      Name        = "${var.project_name}-spot-instance"
      Environment = var.environment
      Type        = "Spot"
    }
  }
}

resource "aws_iam_role" "spot_fleet" {
  count = var.use_spot_instances && var.environment != "prod" ? 1 : 0
  name  = "${var.project_name}-spot-fleet-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "spotfleet.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "spot_fleet" {
  count      = var.use_spot_instances && var.environment != "prod" ? 1 : 0
  role       = aws_iam_role.spot_fleet[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2SpotFleetTaggingRole"
}

# ================================
# Reserved Instance Recommendations (Output Only)
# ================================

data "aws_ce_cost_forecast" "monthly" {
  time_unit   = "MONTHLY"
  metric      = "UNBLENDED_COST"
  granularity = "MONTHLY"
  
  time_period {
    start = formatdate("YYYY-MM-DD", timestamp())
    end   = formatdate("YYYY-MM-DD", timeadd(timestamp(), "720h")) # 30 days
  }
  
  filter {
    dimension {
      key    = "SERVICE"
      values = ["Amazon Elastic Compute Cloud - Compute"]
    }
  }
}

# ================================
# Auto-Stop for Development Resources
# ================================

# Lambda function to stop dev resources
resource "aws_lambda_function" "stop_dev_resources" {
  count = var.environment != "prod" ? 1 : 0
  
  filename         = "${path.module}/lambda/stop-dev-resources.zip"
  function_name    = "${var.project_name}-stop-dev-resources"
  role            = aws_iam_role.lambda_scheduler[0].arn
  handler         = "index.handler"
  runtime         = "nodejs18.x"
  timeout         = 60
  
  environment {
    variables = {
      CLUSTER_NAME = aws_ecs_cluster.main.name
      SERVICE_NAME = aws_ecs_service.nextjs.name
      RDS_INSTANCE = aws_db_instance.postgres.id
    }
  }
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "Cost optimization"
  }
}

# Lambda function to start dev resources
resource "aws_lambda_function" "start_dev_resources" {
  count = var.environment != "prod" ? 1 : 0
  
  filename         = "${path.module}/lambda/start-dev-resources.zip"
  function_name    = "${var.project_name}-start-dev-resources"
  role            = aws_iam_role.lambda_scheduler[0].arn
  handler         = "index.handler"
  runtime         = "nodejs18.x"
  timeout         = 60
  
  environment {
    variables = {
      CLUSTER_NAME = aws_ecs_cluster.main.name
      SERVICE_NAME = aws_ecs_service.nextjs.name
      RDS_INSTANCE = aws_db_instance.postgres.id
    }
  }
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "Cost optimization"
  }
}

# EventBridge rules for scheduling
resource "aws_cloudwatch_event_rule" "stop_dev_resources" {
  count               = var.environment != "prod" ? 1 : 0
  name                = "${var.project_name}-stop-dev-resources"
  description         = "Stop development resources at night"
  schedule_expression = "cron(0 20 ? * MON-FRI *)" # 8 PM weekdays
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_event_rule" "start_dev_resources" {
  count               = var.environment != "prod" ? 1 : 0
  name                = "${var.project_name}-start-dev-resources"
  description         = "Start development resources in the morning"
  schedule_expression = "cron(0 8 ? * MON-FRI *)" # 8 AM weekdays
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_event_target" "stop_dev_resources" {
  count     = var.environment != "prod" ? 1 : 0
  rule      = aws_cloudwatch_event_rule.stop_dev_resources[0].name
  target_id = "StopDevResourcesTarget"
  arn       = aws_lambda_function.stop_dev_resources[0].arn
}

resource "aws_cloudwatch_event_target" "start_dev_resources" {
  count     = var.environment != "prod" ? 1 : 0
  rule      = aws_cloudwatch_event_rule.start_dev_resources[0].name
  target_id = "StartDevResourcesTarget"
  arn       = aws_lambda_function.start_dev_resources[0].arn
}

# IAM role for Lambda scheduler
resource "aws_iam_role" "lambda_scheduler" {
  count = var.environment != "prod" ? 1 : 0
  name  = "${var.project_name}-lambda-scheduler-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "lambda_scheduler" {
  count = var.environment != "prod" ? 1 : 0
  name  = "${var.project_name}-lambda-scheduler-policy"
  role  = aws_iam_role.lambda_scheduler[0].id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices",
          "rds:StopDBInstance",
          "rds:StartDBInstance",
          "rds:DescribeDBInstances",
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      }
    ]
  })
}

# ================================
# Cost Reports
# ================================

resource "aws_cur_report_definition" "main" {
  report_name                = "${var.project_name}-cost-report"
  time_unit                  = "DAILY"
  format                     = "Parquet"
  compression                = "Parquet"
  additional_schema_elements = ["RESOURCES"]
  s3_bucket                  = aws_s3_bucket.cost_reports.bucket
  s3_prefix                  = "reports"
  s3_region                  = var.aws_region
  additional_artifacts       = ["QUICKSIGHT"]
  refresh_closed_reports     = true
  report_versioning          = "OVERWRITE_REPORT"
}

resource "aws_s3_bucket" "cost_reports" {
  bucket = "${var.project_name}-${var.environment}-cost-reports"
  
  tags = {
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "Cost reports"
  }
}

# ================================
# Variables for Cost Optimization
# ================================

variable "budget_notification_email" {
  description = "Email for budget notifications"
  type        = string
}

variable "key_pair_name" {
  description = "EC2 key pair name"
  type        = string
  default     = ""
}

# ================================
# Cost Optimization Outputs
# ================================

output "cost_optimization_summary" {
  description = "Cost optimization recommendations"
  value = {
    current_environment = var.environment
    spot_instances_enabled = var.use_spot_instances
    savings_plan_enabled = var.use_savings_plan
    auto_stop_enabled = var.environment != "prod"
    estimated_monthly_cost = {
      without_optimization = var.environment == "prod" ? 150 : 75
      with_spot_instances = var.use_spot_instances ? "30% reduction" : "No reduction"
      with_savings_plan = var.use_savings_plan ? "30-50% reduction" : "No reduction"
      with_auto_stop = var.environment != "prod" ? "40% reduction (nights/weekends)" : "N/A"
    }
    recommendations = [
      var.use_savings_plan ? null : "Consider AWS Savings Plan for 30% discount",
      var.use_spot_instances ? null : "Enable Spot Instances for dev/staging",
      var.environment != "prod" ? null : "Use separate dev environment with auto-stop",
      "Review Reserved Instance recommendations in AWS Cost Explorer",
      "Enable S3 Intelligent-Tiering for automatic cost optimization"
    ]
  }
}

# Data source for AMI
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]
  
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}
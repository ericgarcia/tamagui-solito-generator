# EC2 Instance for Docker Compose Stack

# Key Pair for SSH access
resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-key"
  public_key = file("~/.ssh/id_rsa.pub")
  
  tags = local.common_tags
}

# EC2 Instance
resource "aws_instance" "docker_host" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  key_name              = aws_key_pair.main.key_name
  iam_instance_profile  = aws_iam_instance_profile.docker_host.name
  
  subnet_id                   = aws_subnet.public[0].id
  vpc_security_group_ids      = [aws_security_group.docker_host.id]
  associate_public_ip_address = true
  
  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true
    
    tags = merge(local.common_tags, {
      Name = "${var.project_name}-root-volume"
    })
  }
  
  # Additional data volume for Docker
  ebs_block_device {
    device_name = "/dev/sdf"
    volume_type = "gp3"
    volume_size = var.data_volume_size
    encrypted   = true
    
    tags = merge(local.common_tags, {
      Name = "${var.project_name}-data-volume"
    })
  }
  
  user_data = templatefile("${path.module}/scripts/user-data.sh", {
    project_name = var.project_name
    domain       = var.domain
    aws_region   = var.aws_region
  })
  
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-docker-host"
    Type = "DockerHost"
  })
  
  lifecycle {
    create_before_destroy = true
  }
}

# Elastic IP for consistent addressing
resource "aws_eip" "docker_host" {
  instance = aws_instance.docker_host.id
  domain   = "vpc"
  
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-eip"
  })
}

# Security Group for Docker Host
resource "aws_security_group" "docker_host" {
  name_prefix = "${var.project_name}-docker-"
  vpc_id      = aws_vpc.main.id
  description = "Security group for Docker host"
  
  # HTTP
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP"
  }
  
  # HTTPS
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS"
  }
  
  # SSH (restrict to your IP in production)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # TODO: Restrict to specific IPs
    description = "SSH"
  }
  
  # Portainer
  ingress {
    from_port   = 9000
    to_port     = 9000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Will be protected by Traefik auth
    description = "Portainer"
  }
  
  # Allow all outbound
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound"
  }
  
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-docker-sg"
  })
}

# Data source for latest Ubuntu AMI
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]  # Canonical
  
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# S3 Bucket for backups
resource "aws_s3_bucket" "backups" {
  bucket = "${var.project_name}-backups-${data.aws_caller_identity.current.account_id}"
  
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-backups"
  })
}

# S3 Bucket versioning
resource "aws_s3_bucket_versioning" "backups" {
  bucket = aws_s3_bucket.backups.id
  
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 Bucket lifecycle for backup rotation
resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id
  
  rule {
    id     = "backup-rotation"
    status = "Enabled"
    
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
    
    transition {
      days          = 90
      storage_class = "GLACIER"
    }
    
    expiration {
      days = 365
    }
  }
}

# IAM Role for EC2 instance
resource "aws_iam_role" "docker_host" {
  name = "${var.project_name}-docker-host"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
  
  tags = local.common_tags
}

# IAM Role Policy for S3 access
resource "aws_iam_role_policy" "docker_host_s3" {
  name = "${var.project_name}-docker-host-s3"
  role = aws_iam_role.docker_host.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.backups.arn,
          "${aws_s3_bucket.backups.arn}/*"
        ]
      }
    ]
  })
}

# IAM Role Policy for SSM access
resource "aws_iam_role_policy" "docker_host_ssm" {
  name = "${var.project_name}-docker-host-ssm"
  role = aws_iam_role.docker_host.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath"
        ]
        Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project_name}/*"
      }
    ]
  })
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "docker_host" {
  name = "${var.project_name}-docker-host"
  role = aws_iam_role.docker_host.name
}
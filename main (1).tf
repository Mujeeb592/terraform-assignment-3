terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "ap-southeast-2"
}

provider "aws" {
  region = var.region
}

# Latest Amazon Linux 2023 AMI
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "ec2" {
  name        = "assignment3-ec2-sg"
  description = "EC2 security group (outbound only)"
  vpc_id      = data.aws_vpc.default.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "rds" {
  name        = "assignment3-rds-sg"
  description = "Allow MySQL only from the EC2 instance"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
  }
}

# 1. EC2 instance
resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.ec2.id]

  tags = {
    Name = "assignment3-ec2"
  }
}

# 2. MySQL RDS instance
resource "aws_db_instance" "mysql" {
  identifier             = "assignment3-mysql"
  engine                 = "mysql"
  engine_version         = "8.4"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "assignmentdb"
  username               = "admin"
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  skip_final_snapshot    = true

  # AWS generates the password and keeps it in Secrets Manager,
  # so no password is stored in the public repository
  manage_master_user_password = true
}

# 3. S3 bucket (AWS adds a unique suffix to the prefix)
resource "aws_s3_bucket" "assignment" {
  bucket_prefix = "terraform-assignment3-"
}

output "ec2_instance_id" {
  value = aws_instance.web.id
}

output "ec2_public_ip" {
  value = aws_instance.web.public_ip
}

output "rds_endpoint" {
  value = aws_db_instance.mysql.endpoint
}

output "s3_bucket_name" {
  value = aws_s3_bucket.assignment.bucket
}

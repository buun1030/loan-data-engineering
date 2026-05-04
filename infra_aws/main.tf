terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "rds_sg" {
  name        = "los_portfolio_rds_sg"
  description = "Allow inbound traffic from my local IP"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Allow PostgreSQL from anywhere (demo only - tighten in production)"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_instance" "los_postgres" {
  identifier        = "los-portfolio-db"
  allocated_storage = 20
  storage_type      = "gp2"
  engine            = "postgres"
  engine_version    = "16"
  instance_class    = "db.t3.micro"

  db_name  = var.rds_database
  username = var.rds_user
  password = var.rds_password

  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  publicly_accessible    = true
  skip_final_snapshot    = true
}

output "rds_endpoint" {
  description = "RDS endpoint host:port."
  value       = aws_db_instance.los_postgres.endpoint
}

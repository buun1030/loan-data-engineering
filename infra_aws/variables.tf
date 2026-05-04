variable "aws_region" {
  type        = string
  description = "AWS region for the RDS instance."
}

variable "rds_database" {
  type        = string
  description = "Initial database name on the RDS instance."
}

variable "rds_user" {
  type        = string
  description = "Master username for RDS."
}

variable "rds_password" {
  type        = string
  description = "Master password for RDS."
  sensitive   = true
}

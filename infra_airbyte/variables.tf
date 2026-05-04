variable "airbyte_server_url" {
  type        = string
  description = "Airbyte API base URL (e.g. http://localhost:8000/api/public/v1)."
}

variable "airbyte_workspace_id" {
  type        = string
  description = "Airbyte workspace UUID."
}

variable "airbyte_username" {
  type        = string
  description = "Airbyte API basic-auth username."
}

variable "airbyte_password" {
  type        = string
  description = "Airbyte API basic-auth password."
  sensitive   = true
}

variable "rds_host" {
  type        = string
  description = "RDS endpoint host (no port)."
}

variable "rds_port" {
  type        = number
  description = "RDS port."
  default     = 5432
}

variable "rds_database" {
  type        = string
  description = "RDS database name."
}

variable "rds_user" {
  type        = string
  description = "RDS username."
}

variable "rds_password" {
  type        = string
  description = "RDS password."
  sensitive   = true
}

variable "gcp_keyfile_path" {
  type        = string
  description = "Absolute path to the GCP service-account JSON key on the Terraform host."
}

variable "gcp_project" {
  type        = string
  description = "GCP project ID hosting BigQuery."
}

variable "gcp_dataset_raw" {
  type        = string
  description = "BigQuery dataset for Airbyte raw load (e.g. los_data_warehouse)."
}

variable "gcp_location" {
  type        = string
  description = "BigQuery dataset location (e.g. us-central1)."
}

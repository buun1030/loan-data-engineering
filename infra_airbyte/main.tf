terraform {
  required_providers {
    airbyte = {
      source  = "airbytehq/airbyte"
      version = "~> 0.4.0"
    }
  }
}

provider "airbyte" {
  server_url = var.airbyte_server_url
  username   = var.airbyte_username
  password   = var.airbyte_password
}

# ---------------------------------------------------------
# Source: AWS RDS (Postgres)
# ---------------------------------------------------------
resource "airbyte_source_postgres" "rds_los_db" {
  name         = "aws-rds-los-db"
  workspace_id = var.airbyte_workspace_id

  configuration = {
    host     = var.rds_host
    port     = var.rds_port
    database = var.rds_database
    username = var.rds_user
    password = var.rds_password
    ssl_mode = {
      require = {}
    }
  }
}

# ---------------------------------------------------------
# Destination: Google BigQuery
# ---------------------------------------------------------
resource "airbyte_destination_bigquery" "gcp_bq" {
  name         = "gcp-bigquery-los"
  workspace_id = var.airbyte_workspace_id

  configuration = {
    project_id       = var.gcp_project
    dataset_id       = var.gcp_dataset_raw
    dataset_location = var.gcp_location
    loading_method = {
      standard_inserts = {}
    }
    credentials_json = file(var.gcp_keyfile_path)
  }
}

# ---------------------------------------------------------
# Connection
# ---------------------------------------------------------
resource "airbyte_connection" "rds_to_bq" {
  name           = "RDS to BigQuery Pipeline"
  source_id      = airbyte_source_postgres.rds_los_db.source_id
  destination_id = airbyte_destination_bigquery.gcp_bq.destination_id

  namespace_definition = "custom_format"
  namespace_format     = var.gcp_dataset_raw

  schedule = {
    schedule_type = "manual"
  }

  configurations = {
    streams = [
      {
        name      = "case"
        sync_mode = "full_refresh_overwrite"
      },
      {
        name      = "booking_report"
        sync_mode = "full_refresh_overwrite"
      },
      {
        name      = "customer_data"
        sync_mode = "full_refresh_overwrite"
      }
    ]
  }
}

# ---------------------------------------------------------
# Outputs
# ---------------------------------------------------------
output "airbyte_connection_id" {
  description = "UUID of the RDS-to-BigQuery connection. Set this as the 'airbyte_connection_id' Airflow Variable."
  value       = airbyte_connection.rds_to_bq.connection_id
}

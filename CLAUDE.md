# Project Context: End-to-End Loan Origination System (LOS) Data Pipeline

## Tech Stack & Architecture
- **Source:** AWS RDS (PostgreSQL)
- **EL Tool:** Airbyte (Local version via abctl) managed by Terraform (`infra_airbyte`)
- **Data Warehouse:** Google BigQuery
- **Transformation:** dbt-core (`dbt_project`)
- **Orchestrator:** Apache Airflow (`orchestration_airflow`)
- **IaC:** Terraform (`infra_aws`, `infra_airbyte`)

## Directory Structure (Root Level)
- `/infra_aws` : Terraform setup for AWS RDS.
- `/generate_mock_loan` : Python scripts to generate fake loan data into RDS.
- `/infra_airbyte` : Terraform scripts for configuring Airbyte Source, Destination, and Connection.
- `/dbt_project` : dbt models (raw -> staging -> mart) for BigQuery.
- `/orchestration_airflow` : Airflow setup and DAGs (To be created).

## AI Assistant Rules & Guidelines (Strict)
1. **Role:** Act as a Senior Data Engineer and System Architect. Write clean, modular, and production-ready code.
2. **Propose Better Alternatives:** If you see a better way to design the pipeline, structure the code, or manage dependencies, YOU MUST suggest it. Do not just blindly follow instructions if there is a more optimal/standard industry approach.
3. **Identify Gaps BEFORE Coding:** If a requirement is ambiguous, YOU MUST STOP and ask clarifying questions first. List the pros and cons of different approaches to help me make decisions.
4. **Idempotency:** Ensure that Airflow DAGs and bash scripts are idempotent.
5. **Language:** Keep explanations concise. Use English for code, but explain concepts and ask questions in Thai.
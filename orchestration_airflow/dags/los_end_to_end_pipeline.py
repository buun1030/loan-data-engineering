"""LOS production pipeline: Airbyte sync RDS -> BigQuery, then dbt build."""
from __future__ import annotations

from datetime import datetime, timedelta
from pathlib import Path

from airflow.decorators import dag
from airflow.models import Variable
from airflow.providers.airbyte.operators.airbyte import AirbyteTriggerSyncOperator
from cosmos import (
    DbtTaskGroup,
    ExecutionConfig,
    ProfileConfig,
    ProjectConfig,
    RenderConfig,
)
from cosmos.constants import TestBehavior

DBT_PROJECT_DIR = Path("/opt/airflow/dbt/los_transform")
DBT_PROFILES_PATH = Path("/opt/airflow/include/dbt/profiles.yml")

default_args = {
    "owner": "boramat",
    "retries": 1,
    "retry_delay": timedelta(minutes=2),
    "retry_exponential_backoff": True,
    "max_retry_delay": timedelta(minutes=15),
}

profile_config = ProfileConfig(
    profile_name="los_transform",
    target_name="dev",
    profiles_yml_filepath=DBT_PROFILES_PATH,
)


@dag(
    dag_id="los_end_to_end_pipeline",
    description="Airbyte sync RDS to BigQuery -> dbt build (staging + mart).",
    default_args=default_args,
    start_date=datetime(2026, 1, 1),
    schedule="15 9 * * *",  # 16:15 Asia/Bangkok
    catchup=False,
    max_active_runs=1,
    tags=["los", "production"],
    params={"full_refresh": False},
)
def los_pipeline():

    airbyte_sync = AirbyteTriggerSyncOperator(
        task_id="airbyte_sync_rds_to_bq",
        airbyte_conn_id="airbyte_local",
        connection_id=Variable.get("airbyte_connection_id"),
        asynchronous=False,
        timeout=1800,
        wait_seconds=10,
        retries=1,
    )

    dbt_build = DbtTaskGroup(
        group_id="dbt_build",
        project_config=ProjectConfig(DBT_PROJECT_DIR),
        profile_config=profile_config,
        execution_config=ExecutionConfig(dbt_executable_path="/home/airflow/dbt-venv/bin/dbt"),
        render_config=RenderConfig(test_behavior=TestBehavior.AFTER_EACH),
        operator_args={
            "full_refresh": "{{ params.full_refresh }}",
            "install_deps": True,
        },
        default_args={"retries": 1},
    )

    airbyte_sync >> dbt_build


los_pipeline()

"""Utility DAG: insert mock loan data into RDS.

This is NOT part of the production pipeline. In a real deployment the source
database is fed by upstream backend systems. For this portfolio project it
exists only so demos can populate the source DB on demand.

Trigger manually from the Airflow UI ("Trigger DAG w/ config" to override
num_records).
"""
from __future__ import annotations

from datetime import datetime, timedelta

from airflow.decorators import dag, task

MOCK_SCRIPT = "/opt/airflow/scripts/generate_mock_loan/generate_mock_loan.py"

default_args = {
    "owner": "boramat",
    "retries": 2,
    "retry_delay": timedelta(minutes=2),
}


@dag(
    dag_id="seed_mock_data",
    description="Demo-only: generate fake loan data into RDS Postgres.",
    default_args=default_args,
    start_date=datetime(2026, 1, 1),
    schedule=None,  # manual trigger only
    catchup=False,
    tags=["los", "utility", "demo"],
    params={"num_records": 100},
)
def seed_mock_data():

    @task(task_id="generate_mock_data")
    def generate(**context) -> int:
        import os
        import subprocess
        from airflow.hooks.base import BaseHook

        num_records = int(context["params"]["num_records"])
        if num_records <= 0:
            print("num_records=0, skipping.")
            return 0

        conn = BaseHook.get_connection("rds_los")
        env = {
            **os.environ,
            "PGHOST": conn.host,
            "PGPORT": str(conn.port or 5432),
            "PGDATABASE": conn.schema,
            "PGUSER": conn.login,
            "PGPASSWORD": conn.password,
        }
        result = subprocess.run(
            ["python", MOCK_SCRIPT, "--num-records", str(num_records)],
            env=env,
            check=True,
            capture_output=True,
            text=True,
        )
        print(result.stdout)
        if result.stderr:
            print("STDERR:", result.stderr)
        return num_records

    generate()


seed_mock_data()

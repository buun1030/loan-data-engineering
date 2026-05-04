FROM apache/airflow:2.10.2-python3.11

USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

USER airflow

# Airflow + Cosmos + Airbyte provider, pinned via the official Airflow constraints file
COPY requirements.txt /requirements.txt
RUN pip install --no-cache-dir -r /requirements.txt \
    --constraint "https://raw.githubusercontent.com/apache/airflow/constraints-2.10.2/constraints-3.11.txt"

# dbt lives in its own venv so its (large) dependency tree never collides with Airflow's.
# Cosmos invokes this binary via ExecutionConfig(dbt_executable_path=...).
RUN python -m venv /home/airflow/dbt-venv \
    && /home/airflow/dbt-venv/bin/pip install --no-cache-dir \
        dbt-core==1.8.7 \
        dbt-bigquery==1.8.2

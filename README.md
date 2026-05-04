# LOS Data Engineering Pipeline

End-to-end data pipeline for a Loan Origination System (LOS):

```
generate_mock_loan.py  →  AWS RDS (Postgres)  →  Airbyte  →  BigQuery raw  →  dbt  →  BigQuery marts
                                                                                       ↑
                                              Apache Airflow (orchestrates all of the above)
```

## Tech stack

| Layer | Tool | Folder |
|---|---|---|
| Mock data generator | Python (psycopg2 + Faker) | `generate_mock_loan/` |
| Source DB | AWS RDS Postgres | `infra_aws/` (Terraform) |
| EL (Extract & Load) | Airbyte (local, via `abctl`) | `infra_airbyte/` (Terraform) |
| Data Warehouse | Google BigQuery | (cloud) |
| Transformation | dbt-core | `dbt_project/` |
| Orchestration | Apache Airflow + Cosmos | `orchestration_airflow/` |

## Folder structure

```
loan-data-engineering/
├── .env                       # ← single source of truth (gitignored)
├── .env.example               # ← template, safe to commit
├── .gitignore
├── README.md                  # ← you are here
│
├── infra_aws/                 # Terraform: RDS Postgres
│   ├── main.tf
│   └── variables.tf
│
├── infra_airbyte/             # Terraform: Airbyte source/destination/connection
│   ├── main.tf
│   └── variables.tf
│
├── generate_mock_loan/        # Python script: insert fake loan data into RDS
│   └── generate_mock_loan.py
│
├── dbt_project/los_transform/ # dbt models (raw → staging → mart)
│
└── orchestration_airflow/     # Airflow stack (Docker Compose)
    ├── Dockerfile
    ├── docker-compose.yaml
    ├── requirements.txt
    ├── dags/
    │   └── los_end_to_end_pipeline.py
    └── include/dbt/profiles.yml
```

## How configuration flows

A single `.env` at the repo root is consumed by **everything**:

```
.env
├──→ Terraform (TF_VAR_* prefix → auto-mapped to var.*)
├──→ Docker Compose (env_file: ../.env)
├──→ Mock data script (when sourced into shell, see helper command below)
└──→ Local dbt CLI (when sourced into shell)
```

> **Naming rule:** anything used by Terraform is prefixed `TF_VAR_` (lowercase var name). Other vars (Airflow Fernet key, UID, admin password) keep their original names.

## One-time setup

### 1. Create `.env`

```bash
cp .env.example .env
```

Open `.env` and:
- Fill in real values (defaults already match the current AWS/GCP setup)
- Generate `AIRFLOW_FERNET_KEY`:
  ```bash
  openssl rand -base64 32 | tr '+/' '-_'
  ```
  Paste into `AIRFLOW_FERNET_KEY=`

### 2. Provision RDS (if not already up)

```bash
cd infra_aws
set -a; source ../.env; set +a   # load TF_VAR_* into shell
terraform init
terraform apply
```

After it finishes:
```bash
terraform output rds_endpoint
```
Copy the host portion (everything before `:5432`) into `.env` under `TF_VAR_rds_host`.

### 3. Seed mock data into RDS

```bash
cd ../generate_mock_loan
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt   # or: pip install psycopg2-binary faker

# Map TF_VAR_* → PG* env vars expected by psycopg2
set -a; source ../.env; set +a
export PGHOST=$TF_VAR_rds_host PGPORT=$TF_VAR_rds_port \
       PGDATABASE=$TF_VAR_rds_database PGUSER=$TF_VAR_rds_user \
       PGPASSWORD=$TF_VAR_rds_password

python generate_mock_loan.py --num-records 50
deactivate
```

This creates `case`, `customer_data`, `booking_report` tables and inserts 50 cases.

### 4. Start local Airbyte (if not already running)

```bash
abctl local install   # or: abctl local credentials, abctl local status
```

Then verify it's reachable at <http://localhost:8000>.

### 5. Provision Airbyte source/destination/connection

```bash
cd ../infra_airbyte
set -a; source ../.env; set +a
terraform init
terraform apply
terraform output -raw airbyte_connection_id   # save this for step 7
```

### 6. Boot up Airflow

```bash
cd ../orchestration_airflow
docker compose up airflow-init     # one-shot: build image, migrate DB, create admin user
docker compose up -d               # start scheduler + webserver
open http://localhost:8080         # admin / admin (or values from .env)
```

**Tip:** if you change `Dockerfile` / `requirements.txt` later, force a clean rebuild:

```bash
docker compose build --no-cache
```

### 7. Set Airflow Variable for the Airbyte connection ID

In Airflow UI → **Admin → Variables → +**:
- Key: `airbyte_connection_id`
- Value: `<UUID printed by terraform output in step 5>`

### 8. Trigger the DAGs

There are two DAGs:

| DAG | Purpose | Schedule |
|---|---|---|
| `seed_mock_data` | Demo-only: insert fake loan rows into RDS | manual |
| `los_end_to_end_pipeline` | Production: Airbyte sync -> dbt build | `30 8 * * *` UTC (15:30 Asia/Bangkok) |

**Demo flow** (manual, full end-to-end):

1. Trigger `seed_mock_data` w/ config `{ "num_records": 100 }` -> wait for success
2. Trigger `los_end_to_end_pipeline` (no config needed, or `{ "full_refresh": true }` to rebuild dbt models from scratch)

In a real deployment the `seed_mock_data` DAG would not exist — production source data is written by upstream backend systems, not by Airflow.

## Common operations

### Re-run the mock data script standalone

```bash
cd generate_mock_loan && source venv/bin/activate
set -a; source ../.env; set +a
export PGHOST=$TF_VAR_rds_host PGPORT=$TF_VAR_rds_port \
       PGDATABASE=$TF_VAR_rds_database PGUSER=$TF_VAR_rds_user \
       PGPASSWORD=$TF_VAR_rds_password
python generate_mock_loan.py --num-records 50
```

### Run dbt locally (outside Airflow)

The Mac-side dbt profile lives at `~/.dbt/profiles.yml` and points to your absolute keyfile path. To run:

```bash
cd dbt_project/los_transform && source ../venv/bin/activate
dbt run
dbt test
```

The Airflow-side dbt profile is separate ([orchestration_airflow/include/dbt/profiles.yml](orchestration_airflow/include/dbt/profiles.yml)) — it points to the keyfile mounted inside the container at `/opt/airflow/keys/sa.json`.

### Reset everything

```bash
# Airflow
cd orchestration_airflow && docker compose down -v

# Airbyte resources
cd ../infra_airbyte && terraform destroy

# RDS (deletes the DB!)
cd ../infra_aws && terraform destroy
```

### Refresh credentials after changing `.env`

- **Terraform:** re-source then re-apply
  ```bash
  set -a; source ../.env; set +a
  terraform apply
  ```
- **Airflow:** restart so docker-compose re-reads `.env`
  ```bash
  cd orchestration_airflow && docker compose down && docker compose up -d
  ```

## Why `set -a; source .env; set +a`?

`set -a` tells the shell "every variable I assign from now on, export it automatically." Then `source .env` runs each `KEY=VALUE` line as an assignment. `set +a` turns the auto-export off so it doesn't leak into later commands. End result: every `TF_VAR_*` line in `.env` becomes an environment variable that Terraform sees.

Without `set -a`, `source .env` only sets shell-local variables — Terraform (a child process) would not inherit them.

> **Tip — install `direnv`** (`brew install direnv`) to skip this every time. Add a `.envrc` with `dotenv` and the shell will auto-load `.env` whenever you `cd` into the project. (Not required, just convenient.)

## Security & git hygiene

The root `.gitignore` excludes:
- `.env`, `*.tfvars`, `*-sa.json`, `los-data-pipeline-*.json` — credentials
- `terraform.tfstate*`, `.terraform/` — state files contain plaintext secrets
- `venv/`, `__pycache__/`, `target/`, `dbt_packages/`, `logs/` — build artifacts

**Before `git init`:** check that nothing already on disk leaks secrets. Run:
```bash
git check-ignore -v .env infra_aws/terraform.tfstate ~/.dbt/profiles.yml 2>/dev/null
# (after git init — confirms .gitignore catches them)
```

**If you ever commit a secret accidentally:**
1. Rotate the credential immediately at its source (RDS password, GCP key, Airbyte password).
2. Use `git filter-repo` (or BFG) to scrub the value from history.
3. Force-push (only safe before others have cloned).

## Is this folder structure standard for data engineering?

Mostly yes, with caveats:

**Standard / good practice you have:**
- Separating IaC by provider (`infra_aws/`, `infra_airbyte/`) — common in monorepos
- Keeping mock-data generator separate from production code
- dbt as its own project with its own venv
- Airflow decoupled from dbt project (Cosmos bridges them)
- Single `.env` at root for local dev

**What real production teams typically add on top:**
1. **Multi-environment** — `infra_aws/envs/{dev,staging,prod}/` with separate state backends (S3 + DynamoDB lock instead of local `terraform.tfstate`)
2. **Secrets manager** instead of `.env` — AWS Secrets Manager / GCP Secret Manager / Vault. Terraform reads, Airflow reads via provider hooks
3. **CI/CD** — `.github/workflows/` running `terraform plan` on PR, `dbt build` on merge, deploying DAGs to managed Airflow (Cloud Composer / MWAA / Astronomer)
4. **Pre-commit hooks** — `terraform fmt`, `dbt parse`, `detect-secrets`, `ruff`
5. **Tests directory** — dbt tests live in `dbt_project/`, but pipeline tests (smoke/integration) often go in a top-level `tests/`
6. **`docs/`** — architecture diagrams, runbooks, on-call playbooks
7. **Monorepo tooling** — `Makefile` or `taskfile.yml` to wrap common commands (`make seed`, `make sync`, `make transform`)

For a portfolio/learning project, what I have is solid and shows clear separation of concerns. The biggest jump to "production-grade" is moving secrets out of `.env` and adding remote Terraform state.

import argparse
import os
import random
import sys
import uuid
from datetime import datetime, timedelta

import psycopg2
import psycopg2.extras
from faker import Faker

fake = Faker('th_TH')

provinces = ['Bangkok', 'Chiang Mai', 'Phuket', 'Khon Kaen', 'Chon Buri', 'Nakhon Ratchasima', 'Songkhla']

CREATE_TABLES_SQL = """
CREATE TABLE IF NOT EXISTS "case" (
    id VARCHAR(255) PRIMARY KEY,
    product_name VARCHAR(255),
    status VARCHAR(50),
    created_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS customer_data (
    case_id VARCHAR(255),
    field_name VARCHAR(255),
    value TEXT,
    is_verified BOOLEAN,
    created_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS booking_report (
    case_id VARCHAR(255),
    latest_status TEXT,
    created_at TIMESTAMPTZ
);
"""


def get_db_config():
    required = ["PGHOST", "PGDATABASE", "PGUSER", "PGPASSWORD"]
    missing = [k for k in required if not os.getenv(k)]
    if missing:
        raise RuntimeError(f"Missing required env vars: {missing}")
    return {
        "host": os.environ["PGHOST"],
        "database": os.environ["PGDATABASE"],
        "user": os.environ["PGUSER"],
        "password": os.environ["PGPASSWORD"],
        "port": os.getenv("PGPORT", "5432"),
    }


def generate_and_insert_mock_data(num_cases: int):
    if num_cases <= 0:
        print(f"num_cases={num_cases}, skipping generation.")
        return

    db_config = get_db_config()
    print(f"Connecting to {db_config['host']}...")
    conn = psycopg2.connect(**db_config)
    try:
        with conn:
            with conn.cursor() as cursor:
                cursor.execute(CREATE_TABLES_SQL)

                case_records = []
                customer_data_records = []
                booking_records = []

                print(f"Generating data for {num_cases} cases...")
                for _ in range(num_cases):
                    case_id = str(uuid.uuid4())
                    created_dt = datetime.now() - timedelta(days=random.randint(1, 5), hours=random.randint(0, 23))
                    created_str = created_dt.strftime('%Y-%m-%d %H:%M:%S')

                    age = random.randint(22, 55)
                    birth_dt = created_dt - timedelta(days=(age * 365) + random.randint(0, 364))
                    birth_date = birth_dt.strftime('%Y-%m-%d')
                    gender = random.choice(['Male', 'Female'])
                    customer_type = random.choice(['New', 'Existing'])

                    loan_type = random.choice(['0101', '0102', '0201', '0202'])
                    product_name = 'Nano-Loan' if loan_type.startswith('02') else 'P-Loan'

                    loan_purpose = random.choice(['Education', 'Business', 'Living', 'Refinance'])
                    loan_period = random.choice(['12', '24', '36', '48', '60'])
                    loan_request = random.choice([50000, 100000, 300000, 500000])
                    campaign = random.choice(['normal_campaign', 'auto_approve_campaign'])

                    income = random.choice([15000, 25000, 40000, 60000, 100000])
                    ncb_grade = random.choice(['A', 'B', 'C', 'D', 'F'])

                    is_bankrupt = 'true' if ncb_grade == 'F' and random.random() < 0.2 else 'false'
                    is_npl_12m = 'true' if ncb_grade in ['D', 'F'] and random.random() < 0.5 else 'false'
                    max_dpd_6m = random.choice(['0', '30', '60', '90']) if ncb_grade in ['C', 'D', 'F'] else '0'
                    is_amlo = 'true' if random.random() < 0.01 else 'false'

                    ncb_debt_installment = random.randint(1000, int(income * 0.9))
                    dsr = round(ncb_debt_installment / income, 2)

                    avg_credit_amt = income + random.randint(-2000, 5000)
                    total_credit_amt = avg_credit_amt * 6
                    total_debit_amt = int(total_credit_amt * random.uniform(0.7, 1.1))

                    status = 'completed'
                    approved_amount = loan_request

                    if is_bankrupt == 'true' or is_amlo == 'true' or is_npl_12m == 'true' or max_dpd_6m == '90':
                        status = 'rejected'
                    elif dsr > 0.8 or ncb_grade == 'F' or random.random() < 0.15:
                        status = 'rejected'

                    if status == 'completed':
                        chance = random.randint(1, 100)
                        if campaign == 'normal_campaign' and chance <= 30:
                            status = 'verifying'
                            approved_amount = None
                        elif 80 <= chance <= 85:
                            status = 'book_error'
                            approved_amount = loan_request if random.random() < 0.6 else int(loan_request * 0.8)
                        elif 86 <= chance <= 90:
                            status = 'answering'
                            approved_amount = None
                        else:
                            approved_amount = loan_request if random.random() < 0.6 else int(loan_request * 0.8)

                    customer_data_entries = [
                        ('_customerInfo.ageYears', str(age)),
                        ('birthDate', birth_date),
                        ('gender', gender),
                        ('_customerInfo.customerType', customer_type),
                        ('_addresses.1.province', random.choice(provinces)),
                        ('_addresses.2.province', random.choice(provinces)),
                        ('_loan.loanType', loan_type),
                        ('_loan.loanPurpose', loan_purpose),
                        ('_loan.loanPeriodInMonth', loan_period),
                        ('_loan.loanRequest', str(loan_request)),
                        ('_loan.campaign', campaign),
                        ('thinker.incomeAmount', str(income)),
                        ('_credit.ncbGrade', ncb_grade),
                        ('_credit.isNplIn12m', is_npl_12m),
                        ('_credit.maxDpdIn6m', max_dpd_6m),
                        ('_credit.isFoundBankruptcy', is_bankrupt),
                        ('_credit.foundInAmlo', is_amlo),
                        ('_credit.ncbDebtInstallment', str(ncb_debt_installment)),
                        ('_credit.debtServiceRatio', str(dsr)),
                        ('_digitalStatement.averageTotalCreditAmount', str(avg_credit_amt)),
                        ('_digitalStatement.totalCreditAmount', str(total_credit_amt)),
                        ('_digitalStatement.totalDebitAmount', str(total_debit_amt)),
                    ]

                    if campaign == 'auto_approve_campaign':
                        risk_level = 'Low' if ncb_grade in ['A', 'B'] else 'High' if ncb_grade in ['D', 'F'] else 'Medium'
                        customer_data_entries.append(('riskLevel', risk_level))

                    if approved_amount is not None:
                        customer_data_entries.append(('thinker.approvedAmount', str(approved_amount)))

                    case_records.append((case_id, product_name, status, created_str))

                    for field, value in customer_data_entries:
                        is_verified = True
                        if campaign == 'normal_campaign' and status == 'verifying':
                            is_verified = random.choice([True, False])
                        customer_data_records.append((case_id, field, value, is_verified, created_str))

                    if status in ['completed', 'book_error']:
                        booking_dt = created_dt + timedelta(hours=random.randint(1, 5))
                        booking_str = booking_dt.strftime('%Y-%m-%d %H:%M:%S')
                        b_status = 'completed' if status == 'completed' else 'failed'
                        booking_records.append((case_id, b_status, booking_str))

                print("Executing Bulk Inserts (single transaction)...")
                psycopg2.extras.execute_values(
                    cursor,
                    """INSERT INTO "case" (id, product_name, status, created_at) VALUES %s""",
                    case_records,
                )
                psycopg2.extras.execute_values(
                    cursor,
                    """INSERT INTO customer_data (case_id, field_name, value, is_verified, created_at) VALUES %s""",
                    customer_data_records,
                )
                if booking_records:
                    psycopg2.extras.execute_values(
                        cursor,
                        """INSERT INTO booking_report (case_id, latest_status, created_at) VALUES %s""",
                        booking_records,
                    )

                print(
                    f"Inserted {num_cases} cases, "
                    f"{len(customer_data_records)} customer_data rows, "
                    f"{len(booking_records)} booking rows."
                )
    finally:
        conn.close()
        print("Connection closed.")


def main():
    parser = argparse.ArgumentParser(description="Generate mock loan data into RDS Postgres.")
    parser.add_argument(
        "--num-records",
        type=int,
        default=int(os.getenv("NUM_RECORDS", "50")),
        help="Number of cases to generate. 0 = skip.",
    )
    args = parser.parse_args()
    generate_and_insert_mock_data(args.num_records)


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print(f"FATAL: {e}", file=sys.stderr)
        sys.exit(1)

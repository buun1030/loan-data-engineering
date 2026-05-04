-- สเต็ป 1: ดึงข้อมูลดิบ
WITH raw_customer_data AS (
    SELECT * FROM `los-data-pipeline.los_data_warehouse.customer_data`
),

-- สเต็ป 2: ทำการ Pivot หมุนข้อมูล พร้อมแปลง Data Type และ Clean ข้อมูล
pivoted_data AS (
    SELECT
        case_id,

        -- Customer Info (Clean ข้อความ และจัด Data Type)
        SAFE_CAST(MAX(CASE WHEN field_name = '_customerInfo.ageYears' THEN value END) AS INT64) AS age_years,
        SAFE_CAST(MAX(CASE WHEN field_name = 'birthDate' THEN value END) AS DATE) AS birth_date,
        TRIM(UPPER(MAX(CASE WHEN field_name = 'gender' THEN value END))) AS gender,
        TRIM(UPPER(MAX(CASE WHEN field_name = '_customerInfo.customerType' THEN value END))) AS customer_type,
        TRIM(MAX(CASE WHEN field_name = '_addresses.1.province' THEN value END)) AS home_province,
        TRIM(MAX(CASE WHEN field_name = '_addresses.2.province' THEN value END)) AS office_province,

        -- Loan Info
        TRIM(MAX(CASE WHEN field_name = '_loan.loanType' THEN value END)) AS loan_type,
        TRIM(MAX(CASE WHEN field_name = '_loan.loanPurpose' THEN value END)) AS loan_purpose,
        SAFE_CAST(MAX(CASE WHEN field_name = '_loan.loanPeriodInMonth' THEN value END) AS INT64) AS loan_period_in_month,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_loan.loanRequest' THEN value END) AS FLOAT64), 0) AS loan_request,
        TRIM(MAX(CASE WHEN field_name = '_loan.campaign' THEN value END)) AS campaign,

        -- Thinker / Decision (จัดการ NULL ให้เป็น 0)
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = 'thinker.incomeAmount' THEN value END) AS FLOAT64), 0) AS income_amount,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = 'thinker.approvedAmount' THEN value END) AS FLOAT64), 0) AS approved_amount,

        -- Credit Bureau
        TRIM(UPPER(MAX(CASE WHEN field_name = '_credit.ncbGrade' THEN value END))) AS ncb_grade,
        SAFE_CAST(MAX(CASE WHEN field_name = '_credit.isNplIn12m' THEN value END) AS BOOL) AS is_npl_in_12m,
        SAFE_CAST(MAX(CASE WHEN field_name = '_credit.maxDpdIn6m' THEN value END) AS INT64) AS max_dpd_in_6m,
        SAFE_CAST(MAX(CASE WHEN field_name = '_credit.isFoundBankruptcy' THEN value END) AS BOOL) AS is_found_bankruptcy,
        SAFE_CAST(MAX(CASE WHEN field_name = '_credit.foundInAmlo' THEN value END) AS BOOL) AS found_in_amlo,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_credit.ncbDebtInstallment' THEN value END) AS FLOAT64), 0) AS ncb_debt_installment,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_credit.debtServiceRatio' THEN value END) AS FLOAT64), 0) AS debt_service_ratio,

        -- Digital Statement
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_digitalStatement.averageTotalCreditAmount' THEN value END) AS FLOAT64), 0) AS avg_total_credit_amount,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_digitalStatement.totalCreditAmount' THEN value END) AS FLOAT64), 0) AS total_credit_amount,
        COALESCE(SAFE_CAST(MAX(CASE WHEN field_name = '_digitalStatement.totalDebitAmount' THEN value END) AS FLOAT64), 0) AS total_debit_amount,

        -- Risk
        SAFE_CAST(MAX(CASE WHEN field_name = 'riskLevel' THEN value END) AS INT64) AS risk_level,

        -- Timestamps (บังคับเป็น TIMESTAMP ป้องกันกราฟ Time-series พัง)
        SAFE_CAST(MIN(created_at) AS TIMESTAMP) AS profile_started_at,
        SAFE_CAST(MAX(created_at) AS TIMESTAMP) AS profile_last_updated_at

    FROM raw_customer_data
    GROUP BY case_id
)

-- สเต็ป 3: Transform Business Logic
SELECT 
    * EXCEPT(loan_period_in_month), 
    
    CASE 
        WHEN RIGHT(CAST(loan_type AS STRING), 2) = '02' THEN -1
        ELSE loan_period_in_month 
    END AS loan_period_in_month

FROM pivoted_data
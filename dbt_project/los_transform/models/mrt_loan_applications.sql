WITH cases AS (
    SELECT * FROM {{ ref('stg_case') }}
),
bookings AS (
    SELECT * FROM {{ ref('stg_booking_report') }}
),
customers AS (
    SELECT * FROM {{ ref('stg_customer_data') }}
),

final_mart AS (
    SELECT
        -- ดึง Case และคำนวณ Date Dimension
        c.*,
        EXTRACT(DATE FROM c.case_created_at) AS case_created_date,
        EXTRACT(YEAR FROM c.case_created_at) AS case_created_year,
        EXTRACT(MONTH FROM c.case_created_at) AS case_created_month,

        -- ดึง Booking (ยกเว้น case_id เพราะซ้ำกับของ c.) และคำนวณ SLA
        b.* EXCEPT(case_id),
        TIMESTAMP_DIFF(b.booking_created_at, c.case_created_at, MINUTE) AS time_to_book_minutes,

        -- ดึง Customer Info มาทั้งหมดเลย! (ยกเว้น case_id ที่ซ้ำ)
        cust.* EXCEPT(case_id),
        
        -- ทริคเสริม: หา % การอนุมัติ 
        SAFE_DIVIDE(cust.approved_amount, cust.loan_request) AS approval_ratio

    FROM cases AS c
    LEFT JOIN bookings AS b ON c.case_id = b.case_id
    LEFT JOIN customers AS cust ON c.case_id = cust.case_id
)

SELECT * FROM final_mart
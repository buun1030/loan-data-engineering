-- models/stg_booking_report.sql
WITH raw_booking_report AS (
    SELECT * FROM `los-data-pipeline.los_data_warehouse.booking_report`
)

SELECT 
    TRIM(case_id) AS case_id,
    
    -- 1. Clean & Rename: เปลี่ยนชื่อให้รู้ว่าเป็นสถานะของฝั่ง Booking 
    TRIM(LOWER(latest_status)) AS booking_status,
    
    -- 2. Data Type & Rename: เปลี่ยนชื่อให้รู้ว่าเป็นเวลาของการทำ Booking
    SAFE_CAST(created_at AS TIMESTAMP) AS booking_created_at

FROM raw_booking_report
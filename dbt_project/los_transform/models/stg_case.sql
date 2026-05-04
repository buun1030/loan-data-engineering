-- models/stg_case.sql
WITH raw_case AS (
    SELECT * FROM `los-data-pipeline.los_data_warehouse.case`
)

SELECT 
    -- 1. Rename: เปลี่ยน id เป็น case_id ให้เป็นมาตรฐานเดียวกันทั้งโปรเจกต์
    TRIM(id) AS case_id,
    
    -- 2. Clean Text: ตัดช่องว่างและทำเป็นตัวพิมพ์ใหญ่/เล็ก ให้เหมือนกันหมด
    TRIM(UPPER(product_name)) AS product_name,
    TRIM(LOWER(status)) AS case_status,
    
    -- 3. Data Type & Rename: บังคับเป็น Timestamp และเปลี่ยนชื่อให้รู้ว่าเป็นเวลาของ Case
    SAFE_CAST(created_at AS TIMESTAMP) AS case_created_at

FROM raw_case
-- Ten data checks. Each returns the number of problems, and zero is a pass.
-- bronze_reached_silver gives files that landed during this run 10 minutes to be processed.
SELECT check_name, bad = 0 AS passed, bad || ' problems' AS observed
FROM (
    SELECT 'bronze_reached_silver' AS check_name, bad FROM (
        SELECT COUNT(DISTINCT b.encounter_id) AS bad
        FROM BRONZE.ENCOUNTERS_RAW AS b
        LEFT JOIN SILVER.ENCOUNTERS AS e ON e.encounter_id = TRY_TO_NUMBER(b.encounter_id)
        WHERE e.encounter_id IS NULL
            AND (b.source_file IN (SELECT source_file FROM SILVER.ENCOUNTERS)
                OR b.loaded_at < DATEADD(minute, -10, CURRENT_TIMESTAMP()))
    ) AS c1
    UNION ALL
    SELECT 'bronze_ids_valid' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad FROM BRONZE.ENCOUNTERS_RAW
        WHERE TRY_TO_NUMBER(encounter_id) IS NULL OR TRY_TO_NUMBER(patient_nbr) IS NULL
    ) AS c2
    UNION ALL
    SELECT 'silver_encounter_unique' AS check_name, bad FROM (
        SELECT COUNT(*) - COUNT(DISTINCT encounter_id) AS bad FROM SILVER.ENCOUNTERS
    ) AS c3
    UNION ALL
    SELECT 'silver_readmitted_values' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad FROM SILVER.ENCOUNTERS
        WHERE readmitted IS NULL OR readmitted NOT IN ('<30', '>30', 'NO')
    ) AS c4
    UNION ALL
    SELECT 'silver_stay_1_to_14_days' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad FROM SILVER.ENCOUNTERS
        WHERE length_of_stay_days IS NULL OR length_of_stay_days NOT BETWEEN 1 AND 14
    ) AS c5
    UNION ALL
    SELECT 'fact_encounter_unique' AS check_name, bad FROM (
        SELECT COUNT(*) - COUNT(DISTINCT encounter_id) AS bad FROM GOLD.FACT_ENCOUNTER
    ) AS c6
    UNION ALL
    SELECT 'fact_matches_silver' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad
        FROM SILVER.ENCOUNTERS AS e
        FULL OUTER JOIN GOLD.FACT_ENCOUNTER AS f ON f.encounter_id = e.encounter_id
        WHERE e.encounter_id IS NULL OR f.encounter_id IS NULL
    ) AS c7
    UNION ALL
    SELECT 'fact_patient_exists' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad
        FROM GOLD.FACT_ENCOUNTER AS f
        LEFT JOIN GOLD.DIM_PATIENT AS p ON p.patient_id = f.patient_id
        WHERE p.patient_id IS NULL
    ) AS c8
    UNION ALL
    SELECT 'fact_diagnosis_exists' AS check_name, bad FROM (
        SELECT COUNT(*) AS bad
        FROM (
            SELECT primary_diagnosis_code AS code FROM GOLD.FACT_ENCOUNTER
            UNION
            SELECT secondary_diagnosis_code FROM GOLD.FACT_ENCOUNTER
            UNION
            SELECT tertiary_diagnosis_code FROM GOLD.FACT_ENCOUNTER
        ) AS used
        LEFT JOIN GOLD.DIM_DIAGNOSIS AS d ON d.diagnosis_code = used.code
        WHERE d.diagnosis_code IS NULL
    ) AS c9
    UNION ALL
    SELECT 'readmission_rate_5_to_20_pct' AS check_name, bad FROM (
        SELECT IFF(AVG(IFF(is_readmitted_30d, 1, 0)) BETWEEN 0.05 AND 0.20, 0, 1) AS bad
        FROM GOLD.FACT_ENCOUNTER WHERE is_eligible
    ) AS c10
) AS results;

-- ICD-9 code groups follow Strack et al. (2014), the paper that published this dataset.
MERGE INTO GOLD.DIM_DIAGNOSIS AS t
USING (
    SELECT
        diagnosis_code,
        CASE
            WHEN diagnosis_code = 'UNKNOWN' THEN 'Unknown'
            WHEN code_number >= 250 AND code_number < 251 THEN 'Diabetes'
            WHEN code_number >= 390 AND code_number < 460 OR FLOOR(code_number) = 785 THEN 'Circulatory'
            WHEN code_number >= 460 AND code_number < 520 OR FLOOR(code_number) = 786 THEN 'Respiratory'
            WHEN code_number >= 520 AND code_number < 580 OR FLOOR(code_number) = 787 THEN 'Digestive'
            WHEN code_number >= 580 AND code_number < 630 OR FLOOR(code_number) = 788 THEN 'Genitourinary'
            WHEN code_number >= 140 AND code_number < 240 THEN 'Neoplasms'
            WHEN code_number >= 710 AND code_number < 740 THEN 'Musculoskeletal'
            WHEN code_number >= 800 AND code_number < 1000 THEN 'Injury'
            ELSE 'Other'
        END AS diagnosis_group
    FROM (
        SELECT diagnosis_code, TRY_TO_DOUBLE(diagnosis_code) AS code_number
        FROM (
            SELECT diag_1 AS diagnosis_code FROM SILVER.ENCOUNTERS
            UNION
            SELECT diag_2 FROM SILVER.ENCOUNTERS
            UNION
            SELECT diag_3 FROM SILVER.ENCOUNTERS
        ) AS codes
    ) AS numbered
) AS s
ON t.diagnosis_code = s.diagnosis_code
WHEN MATCHED THEN UPDATE SET diagnosis_group = s.diagnosis_group
WHEN NOT MATCHED THEN INSERT (diagnosis_code, diagnosis_group)
VALUES (s.diagnosis_code, s.diagnosis_group);

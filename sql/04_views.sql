-- Rates use eligible encounters only: patients who died or went to hospice cannot be readmitted.
CREATE OR REPLACE VIEW GOLD.V_KPI AS
SELECT
    COUNT(*) AS encounters,
    COUNT(DISTINCT patient_id) AS patients,
    COUNT_IF(is_eligible) AS eligible_encounters,
    COUNT_IF(is_eligible AND is_readmitted_30d) AS readmissions_30d,
    ROUND(100.0 * COUNT_IF(is_eligible AND is_readmitted_30d) / NULLIF(COUNT_IF(is_eligible), 0), 2)
        AS readmission_rate_pct,
    ROUND(AVG(length_of_stay_days), 2) AS avg_length_of_stay_days
FROM GOLD.FACT_ENCOUNTER;

CREATE OR REPLACE VIEW GOLD.V_ENCOUNTER_REPORT AS
SELECT
    f.encounter_id,
    f.age_band,
    p.race,
    p.gender,
    f.admission_type,
    f.payer_code,
    d.diagnosis_group AS primary_diagnosis_group,
    f.length_of_stay_days,
    f.num_medications,
    f.prior_inpatient_visits,
    f.is_eligible,
    IFF(f.is_readmitted_30d, 1, 0) AS readmitted_30d
FROM GOLD.FACT_ENCOUNTER AS f
INNER JOIN GOLD.DIM_PATIENT AS p ON p.patient_id = f.patient_id
INNER JOIN GOLD.DIM_DIAGNOSIS AS d ON d.diagnosis_code = f.primary_diagnosis_code;

-- One row per eligible encounter. Only facts known at discharge, so the outcome cannot leak in.
CREATE OR REPLACE VIEW ML.V_FEATURES AS
SELECT
    e.encounter_id,
    e.patient_id,
    e.age_band,
    e.race,
    e.gender,
    f.admission_type,
    CASE
        WHEN e.discharge_disposition_id IN (1, 6, 8) THEN 'Home'
        WHEN e.discharge_disposition_id IN (18, 25, 26) THEN 'Unknown'
        ELSE 'Other facility'
    END AS discharge_group,
    d.diagnosis_group AS primary_diagnosis_group,
    e.a1c_result,
    e.max_glu_serum,
    e.insulin,
    e.metformin,
    IFF(e.medication_changed, 1, 0) AS medication_changed,
    IFF(e.on_diabetes_medication, 1, 0) AS on_diabetes_medication,
    e.length_of_stay_days,
    e.num_lab_procedures,
    e.num_procedures,
    e.num_medications,
    e.number_outpatient,
    e.number_emergency,
    e.number_inpatient,
    e.number_diagnoses,
    IFF(e.is_readmitted_30d, 1, 0) AS is_readmitted_30d
FROM SILVER.ENCOUNTERS AS e
INNER JOIN GOLD.FACT_ENCOUNTER AS f ON f.encounter_id = e.encounter_id
INNER JOIN GOLD.DIM_DIAGNOSIS AS d ON d.diagnosis_code = e.diag_1
WHERE e.is_eligible;

GRANT USAGE ON DATABASE READMISSION TO ROLE READMIT_ANALYST;
GRANT USAGE ON SCHEMA GOLD TO ROLE READMIT_ANALYST;
GRANT SELECT ON ALL TABLES IN SCHEMA GOLD TO ROLE READMIT_ANALYST;
GRANT SELECT ON ALL VIEWS IN SCHEMA GOLD TO ROLE READMIT_ANALYST;

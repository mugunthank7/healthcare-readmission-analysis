-- Changed silver rows -> one fact row per encounter. A stream reports an update as a DELETE plus
-- an INSERT; the INSERT half holds the new values.
MERGE INTO GOLD.FACT_ENCOUNTER AS t
USING (
    SELECT
        encounter_id,
        patient_id,
        diag_1 AS primary_diagnosis_code,
        diag_2 AS secondary_diagnosis_code,
        diag_3 AS tertiary_diagnosis_code,
        age_band,
        CASE admission_type_id
            WHEN 1 THEN 'Emergency'
            WHEN 2 THEN 'Urgent'
            WHEN 3 THEN 'Elective'
            WHEN 4 THEN 'Newborn'
            WHEN 7 THEN 'Trauma center'
            ELSE 'Unknown'
        END AS admission_type,
        COALESCE(payer_code, 'Unknown') AS payer_code,
        length_of_stay_days,
        num_lab_procedures,
        num_procedures,
        num_medications,
        number_diagnoses,
        number_inpatient AS prior_inpatient_visits,
        number_emergency AS prior_emergency_visits,
        number_outpatient AS prior_outpatient_visits,
        is_eligible,
        is_readmitted_30d
    FROM SILVER.ENCOUNTERS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
) AS s
ON t.encounter_id = s.encounter_id
WHEN MATCHED THEN UPDATE SET
    patient_id = s.patient_id,
    primary_diagnosis_code = s.primary_diagnosis_code,
    secondary_diagnosis_code = s.secondary_diagnosis_code,
    tertiary_diagnosis_code = s.tertiary_diagnosis_code,
    age_band = s.age_band,
    admission_type = s.admission_type,
    payer_code = s.payer_code,
    length_of_stay_days = s.length_of_stay_days,
    num_lab_procedures = s.num_lab_procedures,
    num_procedures = s.num_procedures,
    num_medications = s.num_medications,
    number_diagnoses = s.number_diagnoses,
    prior_inpatient_visits = s.prior_inpatient_visits,
    prior_emergency_visits = s.prior_emergency_visits,
    prior_outpatient_visits = s.prior_outpatient_visits,
    is_eligible = s.is_eligible,
    is_readmitted_30d = s.is_readmitted_30d
WHEN NOT MATCHED THEN INSERT (
    encounter_id,
    patient_id,
    primary_diagnosis_code,
    secondary_diagnosis_code,
    tertiary_diagnosis_code,
    age_band,
    admission_type,
    payer_code,
    length_of_stay_days,
    num_lab_procedures,
    num_procedures,
    num_medications,
    number_diagnoses,
    prior_inpatient_visits,
    prior_emergency_visits,
    prior_outpatient_visits,
    is_eligible,
    is_readmitted_30d
) VALUES (
    s.encounter_id,
    s.patient_id,
    s.primary_diagnosis_code,
    s.secondary_diagnosis_code,
    s.tertiary_diagnosis_code,
    s.age_band,
    s.admission_type,
    s.payer_code,
    s.length_of_stay_days,
    s.num_lab_procedures,
    s.num_procedures,
    s.num_medications,
    s.number_diagnoses,
    s.prior_inpatient_visits,
    s.prior_emergency_visits,
    s.prior_outpatient_visits,
    s.is_eligible,
    s.is_readmitted_30d
);

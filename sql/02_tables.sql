-- Data tables are never replaced by a deploy, only created when missing.
CREATE SCHEMA IF NOT EXISTS BRONZE;
CREATE SCHEMA IF NOT EXISTS SILVER;
CREATE SCHEMA IF NOT EXISTS GOLD;
CREATE SCHEMA IF NOT EXISTS ML;
CREATE SCHEMA IF NOT EXISTS PIPELINE;

-- Bronze: the source as text, append-only, plus where each row came from.
CREATE TABLE IF NOT EXISTS BRONZE.ENCOUNTERS_RAW (
    encounter_id VARCHAR,
    patient_nbr VARCHAR,
    race VARCHAR,
    gender VARCHAR,
    age VARCHAR,
    weight VARCHAR,
    admission_type_id VARCHAR,
    discharge_disposition_id VARCHAR,
    admission_source_id VARCHAR,
    time_in_hospital VARCHAR,
    payer_code VARCHAR,
    medical_specialty VARCHAR,
    num_lab_procedures VARCHAR,
    num_procedures VARCHAR,
    num_medications VARCHAR,
    number_outpatient VARCHAR,
    number_emergency VARCHAR,
    number_inpatient VARCHAR,
    diag_1 VARCHAR,
    diag_2 VARCHAR,
    diag_3 VARCHAR,
    number_diagnoses VARCHAR,
    max_glu_serum VARCHAR,
    a1cresult VARCHAR,
    metformin VARCHAR,
    repaglinide VARCHAR,
    nateglinide VARCHAR,
    chlorpropamide VARCHAR,
    glimepiride VARCHAR,
    acetohexamide VARCHAR,
    glipizide VARCHAR,
    glyburide VARCHAR,
    tolbutamide VARCHAR,
    pioglitazone VARCHAR,
    rosiglitazone VARCHAR,
    acarbose VARCHAR,
    miglitol VARCHAR,
    troglitazone VARCHAR,
    tolazamide VARCHAR,
    examide VARCHAR,
    citoglipton VARCHAR,
    insulin VARCHAR,
    glyburide_metformin VARCHAR,
    glipizide_metformin VARCHAR,
    glimepiride_pioglitazone VARCHAR,
    metformin_rosiglitazone VARCHAR,
    metformin_pioglitazone VARCHAR,
    change VARCHAR,
    diabetesmed VARCHAR,
    readmitted VARCHAR,
    source_file VARCHAR,
    source_row INTEGER,
    loaded_at TIMESTAMP_LTZ
);

-- Silver: one typed, cleaned row per encounter.
CREATE TABLE IF NOT EXISTS SILVER.ENCOUNTERS (
    encounter_id NUMBER(12,0) NOT NULL,
    patient_id NUMBER(12,0) NOT NULL,
    race VARCHAR,
    gender VARCHAR,
    age_band VARCHAR,
    weight_band VARCHAR,
    admission_type_id INTEGER,
    discharge_disposition_id INTEGER,
    admission_source_id INTEGER,
    length_of_stay_days INTEGER,
    payer_code VARCHAR,
    medical_specialty VARCHAR,
    num_lab_procedures INTEGER,
    num_procedures INTEGER,
    num_medications INTEGER,
    number_outpatient INTEGER,
    number_emergency INTEGER,
    number_inpatient INTEGER,
    diag_1 VARCHAR NOT NULL,
    diag_2 VARCHAR NOT NULL,
    diag_3 VARCHAR NOT NULL,
    number_diagnoses INTEGER,
    max_glu_serum VARCHAR,
    a1c_result VARCHAR,
    metformin VARCHAR,
    repaglinide VARCHAR,
    nateglinide VARCHAR,
    chlorpropamide VARCHAR,
    glimepiride VARCHAR,
    acetohexamide VARCHAR,
    glipizide VARCHAR,
    glyburide VARCHAR,
    tolbutamide VARCHAR,
    pioglitazone VARCHAR,
    rosiglitazone VARCHAR,
    acarbose VARCHAR,
    miglitol VARCHAR,
    troglitazone VARCHAR,
    tolazamide VARCHAR,
    examide VARCHAR,
    citoglipton VARCHAR,
    insulin VARCHAR,
    glyburide_metformin VARCHAR,
    glipizide_metformin VARCHAR,
    glimepiride_pioglitazone VARCHAR,
    metformin_rosiglitazone VARCHAR,
    metformin_pioglitazone VARCHAR,
    medication_changed BOOLEAN,
    on_diabetes_medication BOOLEAN,
    readmitted VARCHAR,
    is_eligible BOOLEAN,
    is_readmitted_30d BOOLEAN,
    row_hash VARCHAR,
    source_file VARCHAR,
    loaded_at TIMESTAMP_LTZ
);

-- Gold: star schema for reporting.
CREATE TABLE IF NOT EXISTS GOLD.DIM_PATIENT (
    patient_id NUMBER(12,0) NOT NULL,
    race VARCHAR,
    gender VARCHAR,
    latest_encounter_id NUMBER(12,0),
    encounter_count INTEGER
);

CREATE TABLE IF NOT EXISTS GOLD.DIM_DIAGNOSIS (
    diagnosis_code VARCHAR NOT NULL,
    diagnosis_group VARCHAR
);

CREATE TABLE IF NOT EXISTS GOLD.FACT_ENCOUNTER (
    encounter_id NUMBER(12,0) NOT NULL,
    patient_id NUMBER(12,0) NOT NULL,
    primary_diagnosis_code VARCHAR NOT NULL,
    secondary_diagnosis_code VARCHAR NOT NULL,
    tertiary_diagnosis_code VARCHAR NOT NULL,
    age_band VARCHAR,
    admission_type VARCHAR,
    payer_code VARCHAR,
    length_of_stay_days INTEGER,
    num_lab_procedures INTEGER,
    num_procedures INTEGER,
    num_medications INTEGER,
    number_diagnoses INTEGER,
    prior_inpatient_visits INTEGER,
    prior_emergency_visits INTEGER,
    prior_outpatient_visits INTEGER,
    is_eligible BOOLEAN,
    is_readmitted_30d BOOLEAN
);

CREATE TABLE IF NOT EXISTS GOLD.DQ_RESULTS (
    run_id VARCHAR,
    check_name VARCHAR,
    passed BOOLEAN,
    observed VARCHAR,
    checked_at TIMESTAMP_LTZ
);

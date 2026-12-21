-- Race and gender come from each patient's most recent encounter.
MERGE INTO GOLD.DIM_PATIENT AS t
USING (
    SELECT
        patient_id,
        race,
        gender,
        encounter_id AS latest_encounter_id,
        COUNT(*) OVER (PARTITION BY patient_id) AS encounter_count
    FROM SILVER.ENCOUNTERS
    QUALIFY ROW_NUMBER() OVER (PARTITION BY patient_id ORDER BY encounter_id DESC) = 1
) AS s
ON t.patient_id = s.patient_id
WHEN MATCHED THEN UPDATE SET
    race = s.race,
    gender = s.gender,
    latest_encounter_id = s.latest_encounter_id,
    encounter_count = s.encounter_count
WHEN NOT MATCHED THEN INSERT (patient_id, race, gender, latest_encounter_id, encounter_count)
VALUES (s.patient_id, s.race, s.gender, s.latest_encounter_id, s.encounter_count);

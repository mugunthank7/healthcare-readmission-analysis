"""Reloads, corrections and bad data on a small sample."""

import pytest

COUNTS = """SELECT (SELECT COUNT(*) FROM BRONZE.ENCOUNTERS_RAW),
    (SELECT COUNT(*) FROM SILVER.ENCOUNTERS), (SELECT COUNT(*) FROM GOLD.FACT_ENCOUNTER)"""


@pytest.fixture
def sample(source):
    return source.head(2000)


@pytest.fixture
def ready(warehouse, sample):
    warehouse.ingest(sample, "raw/one.parquet")
    warehouse.run_task_graph()
    return warehouse


def test_same_batch_under_new_name_changes_nothing(ready, sample):
    ready.ingest(sample.head(500), "raw/again.parquet")
    ready.run_task_graph()
    assert tuple(ready.run(COUNTS)[0]) == (2500, 2000, 2000)
    assert ready.value("SELECT COUNT(*) FROM SILVER.ENCOUNTERS_STREAM") == 0
    assert all(ready.checks().values())


def test_corrected_row_updates_silver_and_fact(ready, sample):
    fixed = sample.head(1).assign(time_in_hospital="13")
    ready.ingest(fixed, "raw/fix.parquet")
    ready.run_task_graph()
    key = fixed["encounter_id"].iloc[0]
    for table in ("SILVER.ENCOUNTERS", "GOLD.FACT_ENCOUNTER"):
        assert ready.value(
            f"SELECT length_of_stay_days FROM {table} WHERE encounter_id = {key}") == 13
    assert tuple(ready.run(COUNTS)[0]) == (2001, 2000, 2000)


def test_missing_values_are_cleaned(warehouse, sample):
    row = sample.head(1).assign(race="?", diag_1="?", payer_code="?", a1cresult="None")
    warehouse.ingest(row, "raw/one.parquet")
    warehouse.run_task_graph()
    result = warehouse.run("SELECT race, diag_1, payer_code, a1c_result FROM SILVER.ENCOUNTERS")
    assert tuple(result[0]) == ("Unknown", "UNKNOWN", None, "Not tested")


@pytest.mark.parametrize("code", ["1", "11", "13", "14"])
def test_death_and_hospice_are_not_eligible(warehouse, sample, code):
    warehouse.ingest(sample.head(1).assign(discharge_disposition_id=code), "raw/one.parquet")
    warehouse.run_task_graph()
    assert bool(warehouse.value("SELECT is_eligible FROM GOLD.FACT_ENCOUNTER")) is (code == "1")


# Each statement breaks the data in one way. The named check must notice.
FAULTS = {
    "bronze_reached_silver": "DELETE FROM SILVER.ENCOUNTERS WHERE encounter_id = {key}",
    "bronze_ids_valid": "UPDATE BRONZE.ENCOUNTERS_RAW SET patient_nbr = 'x' WHERE source_row = 0",
    "silver_encounter_unique":
        "INSERT INTO SILVER.ENCOUNTERS SELECT * FROM SILVER.ENCOUNTERS WHERE encounter_id = {key}",
    "silver_readmitted_values":
        "UPDATE SILVER.ENCOUNTERS SET readmitted = 'maybe' WHERE encounter_id = {key}",
    "silver_stay_1_to_14_days":
        "UPDATE SILVER.ENCOUNTERS SET length_of_stay_days = 15 WHERE encounter_id = {key}",
    "fact_encounter_unique":
        "INSERT INTO GOLD.FACT_ENCOUNTER "
        "SELECT * FROM GOLD.FACT_ENCOUNTER WHERE encounter_id = {key}",
    "fact_matches_silver": "DELETE FROM GOLD.FACT_ENCOUNTER WHERE encounter_id = {key}",
    "fact_patient_exists": "DELETE FROM GOLD.DIM_PATIENT WHERE latest_encounter_id = {key}",
    "fact_diagnosis_exists": "DELETE FROM GOLD.DIM_DIAGNOSIS WHERE diagnosis_code = '428'",
    "readmission_rate_5_to_20_pct": "UPDATE GOLD.FACT_ENCOUNTER SET is_readmitted_30d = TRUE",
}


@pytest.mark.parametrize("check", FAULTS)
def test_check_catches_fault(ready, check):
    assert all(ready.checks().values())
    key = ready.value("SELECT MAX(latest_encounter_id) FROM GOLD.DIM_PATIENT")
    ready.run(FAULTS[check].format(key=key))
    assert ready.checks()[check] is False

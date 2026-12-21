"""The whole source file through bronze, silver and gold."""

import pytest

from model.readmission import NUMERIC, train_and_evaluate
from pipeline.warehouse import METRICS_SQL, compare


def test_metrics_match_expected(loaded):
    names = ["bronze_rows", "silver_rows", "fact_rows", "patients", "diagnosis_codes",
             "readmission_rate_pct"]
    metrics = dict(zip(names, loaded.run(METRICS_SQL)[0], strict=True))
    assert compare(metrics) == []


def test_all_ten_checks_pass(loaded):
    checks = loaded.checks()
    assert len(checks) == 10
    assert [name for name, passed in checks.items() if not passed] == []


def test_gold_agrees_with_csv(loaded, source):
    """Recompute the headline rate from the CSV without any project SQL."""
    ended = source["discharge_disposition_id"].isin(["11", "13", "14", "19", "20", "21"])
    eligible = source[~ended]
    rows = loaded.run("SELECT eligible_encounters, readmissions_30d FROM GOLD.V_KPI")
    readmitted = int((eligible["readmitted"] == "<30").sum())
    assert tuple(rows[0]) == (len(eligible), readmitted)


def test_diagnosis_groups(loaded):
    groups = dict(loaded.run("SELECT diagnosis_code, diagnosis_group FROM GOLD.DIM_DIAGNOSIS"))
    expected = {"250.83": "Diabetes", "428": "Circulatory", "785": "Circulatory",
                "486": "Respiratory", "V57": "Other", "UNKNOWN": "Unknown"}
    assert {code: groups[code] for code in expected} == expected


def test_report_view_keeps_every_encounter(loaded):
    assert loaded.value("SELECT COUNT(*) FROM GOLD.V_ENCOUNTER_REPORT") == 101_766


def test_model_auc_on_warehouse_features(loaded):
    cursor = loaded.connection.cursor().execute("SELECT * FROM ML.V_FEATURES")
    _, metrics = train_and_evaluate(cursor.fetch_pandas_all())
    assert len(NUMERIC) == 10
    # Below: the model broke. Above: suspect leakage, since published results are 0.6 to 0.7.
    assert metrics["roc_auc"] == pytest.approx(0.65, abs=0.03)

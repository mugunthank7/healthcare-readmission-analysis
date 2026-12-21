"""Batches, SQL rendering, status comparison and the model split."""

import ast
import re

import pandas as pd
import pytest

from model import readmission
from pipeline import convert, sqlfiles
from pipeline.config import ROOT, SQL_DIR
from pipeline.warehouse import EXPECTED, compare

VARIABLES = {
    "SNOWFLAKE_USER": "SOMEONE", "AZURE_TENANT_ID": "0-0", "AZURE_STORAGE_ACCOUNT": "acct",
    "AZURE_CONTAINER": "encounters", "AZURE_QUEUE": "events", "SKLEARN_VERSION": "1.0",
}


def test_batches_rebuild_the_source(source, tmp_path):
    paths = convert.write_batches(source, tmp_path, 10)
    assert len(paths) == 10
    rebuilt = pd.concat([pd.read_parquet(path) for path in paths], ignore_index=True)
    pd.testing.assert_frame_equal(rebuilt, source)


@pytest.mark.parametrize("path", sorted(SQL_DIR.glob("0*.sql")), ids=lambda path: path.name)
def test_deploy_files_render(path):
    parts = sqlfiles.statements(path.name, VARIABLES)
    assert parts
    assert not re.search(r"\{\{|\$\{", "\n".join(parts))


def test_tasks_run_the_tested_sql():
    tasks = "\n".join(sqlfiles.statements("05_tasks.sql"))
    for path in (SQL_DIR / "transforms").glob("*.sql"):
        assert path.read_text().strip().rstrip(";") in tasks


def test_pipe_loads_every_source_column(source):
    pipe = sqlfiles.render("03_ingest.sql", VARIABLES)
    assert re.findall(r"\$1:(\w+)::VARCHAR", pipe) == list(source.columns)


def test_unsafe_setting_is_refused():
    with pytest.raises(ValueError):
        sqlfiles.render("00_setup.sql", {"SNOWFLAKE_USER": "me; DROP DATABASE x"})


def test_compare_reports_differences():
    assert compare(EXPECTED) == []
    assert compare(EXPECTED | {"patients": 1}) == ["patients: expected 71518, got 1"]
    assert len(compare(EXPECTED | {"readmission_rate_pct": None})) == 1


def test_no_patient_in_both_train_and_test():
    frame = pd.DataFrame({"encounter_id": range(1000), "patient_id": [i // 3 for i in range(1000)]})
    train, test = readmission.split_by_patient(frame)
    assert not set(train["patient_id"]) & set(test["patient_id"])
    assert len(train) + len(test) == 1000


def test_outcome_and_ids_are_not_features():
    features = set(readmission.CATEGORICAL + readmission.NUMERIC)
    assert not features & {"is_readmitted_30d", "readmitted", "encounter_id", "patient_id"}


def test_model_file_fits_in_a_dollar_quoted_procedure():
    text = (ROOT / "model" / "readmission.py").read_text()
    ast.parse(text)
    assert "$$" not in text

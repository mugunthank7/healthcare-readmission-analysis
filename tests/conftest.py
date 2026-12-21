"""Local stand-in for Snowflake.

fakesnow runs Snowflake SQL on DuckDB. It has no streams or tasks, so ``LocalWarehouse`` plays
that part: it fills tables named like the streams, then runs the same SQL files the tasks run.
"""

import fakesnow
import pandas as pd
import pytest
import snowflake.connector.pandas_tools

from pipeline import convert, sqlfiles
from pipeline.config import CSV_PATH

BUSINESS_KEYS = "encounter_id, row_hash"


class LocalWarehouse:
    def __init__(self, connection):
        self.connection = connection
        for name in ("02_tables.sql", "04_views.sql"):
            for sql in sqlfiles.statements(name):
                if not sql.lstrip().startswith("GRANT"):
                    self.run(sql)
        self.run("CREATE TABLE BRONZE.ENCOUNTERS_STREAM AS "
                 "SELECT * FROM BRONZE.ENCOUNTERS_RAW WHERE 1 = 0")

    def run(self, sql):
        with self.connection.cursor() as cursor:
            return cursor.execute(sql).fetchall()

    def value(self, sql):
        return self.run(sql)[0][0]

    def ingest(self, batch, source_file):
        """What Snowpipe does: append the file to bronze, which also feeds the stream."""
        rows = batch.assign(source_file=source_file, source_row=range(len(batch)))
        rows["loaded_at"] = pd.Timestamp.now(tz="UTC")
        rows.columns = [name.upper() for name in rows.columns]
        for table in ("ENCOUNTERS_RAW", "ENCOUNTERS_STREAM"):
            # Called through the module so that fakesnow's replacement is used.
            snowflake.connector.pandas_tools.write_pandas(
                self.connection, rows, table, schema="BRONZE")

    def transform(self, name):
        self.run(sqlfiles.render(f"transforms/{name}.sql").strip().rstrip(";"))

    def run_task_graph(self):
        self.run(f"CREATE OR REPLACE TABLE SILVER.BEFORE_LOAD AS "
                 f"SELECT {BUSINESS_KEYS} FROM SILVER.ENCOUNTERS")
        self.transform("load_silver")
        self.run("DELETE FROM BRONZE.ENCOUNTERS_STREAM")
        self.run("""CREATE OR REPLACE TABLE SILVER.ENCOUNTERS_STREAM AS
            SELECT e.*, 'INSERT' AS METADATA$ACTION FROM SILVER.ENCOUNTERS AS e
            LEFT JOIN SILVER.BEFORE_LOAD AS b
                ON b.encounter_id = e.encounter_id AND b.row_hash = e.row_hash
            WHERE b.encounter_id IS NULL""")
        self.transform("load_dim_patient")
        self.transform("load_dim_diagnosis")
        self.transform("load_fact")

    def checks(self):
        rows = self.run(sqlfiles.render("transforms/checks.sql").strip().rstrip(";"))
        return {name: bool(passed) for name, passed, _ in rows}


@pytest.fixture(scope="session")
def source():
    return convert.read_source(CSV_PATH)


def open_warehouse():
    return LocalWarehouse(snowflake.connector.connect(database="READMISSION", schema="PUBLIC"))


@pytest.fixture
def warehouse():
    with fakesnow.patch():
        yield open_warehouse()


@pytest.fixture(scope="module")
def loaded(source):
    """The full dataset, loaded in two parts. Tests that use it must only read."""
    with fakesnow.patch():
        full = open_warehouse()
        half = len(source) // 2
        full.ingest(source.iloc[:half], "raw/a.parquet")
        full.run_task_graph()
        full.ingest(source.iloc[half:], "raw/b.parquet")
        full.run_task_graph()
        yield full

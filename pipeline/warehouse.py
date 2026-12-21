"""Snowflake connection and the commands that act on it."""

import time

import snowflake.connector

from pipeline import sqlfiles
from pipeline.config import ADMIN_ROLE, DATABASE, WAREHOUSE, Settings

EXPECTED = {
    "bronze_rows": 101_766,
    "silver_rows": 101_766,
    "fact_rows": 101_766,
    "patients": 71_518,
    "diagnosis_codes": 916,
    "readmission_rate_pct": 11.39,
}

METRICS_SQL = """
SELECT
    (SELECT COUNT(*) FROM BRONZE.ENCOUNTERS_RAW)      AS bronze_rows,
    (SELECT COUNT(*) FROM SILVER.ENCOUNTERS)          AS silver_rows,
    (SELECT COUNT(*) FROM GOLD.FACT_ENCOUNTER)        AS fact_rows,
    (SELECT COUNT(*) FROM GOLD.DIM_PATIENT)           AS patients,
    (SELECT COUNT(*) FROM GOLD.DIM_DIAGNOSIS)         AS diagnosis_codes,
    (SELECT readmission_rate_pct FROM GOLD.V_KPI)     AS readmission_rate_pct
"""

LATEST_CHECKS_SQL = """
SELECT check_name, passed, observed, checked_at
FROM GOLD.DQ_RESULTS
QUALIFY RANK() OVER (ORDER BY checked_at DESC, run_id) = 1
ORDER BY check_name
"""


def connect(settings: Settings, role: str = ADMIN_ROLE):
    bootstrap = role == "ACCOUNTADMIN"
    return snowflake.connector.connect(
        account=settings.snowflake_account,
        user=settings.snowflake_user,
        authenticator="SNOWFLAKE_JWT",
        private_key_file=str(settings.private_key_path),
        role=role,
        database=None if bootstrap else DATABASE,
        warehouse=None if bootstrap else WAREHOUSE,
    )


def run_file(connection, name: str, variables: dict[str, str] | None = None) -> None:
    with connection.cursor() as cursor:
        for sql in sqlfiles.statements(name, variables):
            cursor.execute(sql)
    print(f"ran sql/{name}")


def fetch(connection, sql: str) -> list[dict]:
    with connection.cursor() as cursor:
        cursor.execute(sql)
        names = [column[0].lower() for column in cursor.description]
        return [dict(zip(names, row, strict=True)) for row in cursor.fetchall()]


def compare(metrics: dict) -> list[str]:
    """Return one message for every metric that differs from the expected full load."""
    return [
        f"{name}: expected {expected}, got {metrics[name]}"
        for name, expected in EXPECTED.items()
        if metrics[name] is None or round(float(metrics[name]), 2) != expected
    ]


def print_status(connection) -> bool:
    metrics = fetch(connection, METRICS_SQL)[0]
    for name, value in metrics.items():
        print(f"{name:22} {value}  (full load: {EXPECTED[name]})")

    checks = fetch(connection, LATEST_CHECKS_SQL)
    print(f"\nchecks passed: {sum(c['passed'] for c in checks)} of {len(checks)}")
    for check in checks:
        print(f"  {'PASS' if check['passed'] else 'FAIL'}  {check['check_name']}: "
              f"{check['observed']}")

    pipe = fetch(connection, "SELECT SYSTEM$PIPE_STATUS('BRONZE.ENCOUNTERS_PIPE') AS status")
    print(f"\npipe: {pipe[0]['status']}")
    runs = fetch(connection, """
        SELECT name, state, scheduled_time, error_message
        FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(RESULT_LIMIT => 200))
        WHERE database_name = CURRENT_DATABASE() AND state NOT IN ('SKIPPED', 'SCHEDULED')
        ORDER BY scheduled_time DESC LIMIT 12""")
    print("\nrecent task runs:")
    for run in runs:
        print(f"  {run['scheduled_time']:%H:%M:%S} {run['name']:20} {run['state']} "
              f"{run['error_message'] or ''}")

    problems = compare(metrics)
    print("\n" + ("\n".join(problems) if problems else "All metrics match the full load."))
    return not problems and len(checks) == 10 and all(c["passed"] for c in checks)


def wait_for_load(connection, bronze_rows: int, minutes: int = 20) -> None:
    """Wait until Snowpipe has loaded ``bronze_rows`` and the task graph has drained the stream."""
    deadline = time.monotonic() + minutes * 60
    while time.monotonic() < deadline:
        state = fetch(connection, """
            SELECT (SELECT COUNT(*) FROM BRONZE.ENCOUNTERS_RAW) AS bronze,
                   SYSTEM$STREAM_HAS_DATA('BRONZE.ENCOUNTERS_STREAM') AS pending,
                   (SELECT MAX(loaded_at) FROM BRONZE.ENCOUNTERS_RAW)
                       < (SELECT MAX(checked_at) FROM GOLD.DQ_RESULTS) AS checked""")[0]
        print(f"bronze {state['bronze']:,} of {bronze_rows:,}, unprocessed rows: "
              f"{state['pending']}, checked: {bool(state['checked'])}", flush=True)
        if state["bronze"] >= bronze_rows and not state["pending"] and state["checked"]:
            return
        time.sleep(20)
    raise SystemExit("Timed out. Run the status command to see the pipe and task errors.")

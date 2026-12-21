"""Command line entry point: python -m pipeline <command>."""

import argparse
import json

import sklearn

from pipeline import convert, warehouse
from pipeline.config import BATCH_COUNT, BATCH_DIR, CSV_PATH, Settings

DEPLOY_FILES = ["02_tables.sql", "03_ingest.sql", "04_views.sql", "05_tasks.sql"]


def main() -> None:
    parser = argparse.ArgumentParser(prog="python -m pipeline")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("convert", help="write the Parquet batches")
    commands.add_parser("setup", help="create the roles, warehouse, database and schemas")
    commands.add_parser("integrations", help="create the Azure integrations, print consent links")
    commands.add_parser("deploy", help="create tables, pipe, streams, views and tasks")
    upload = commands.add_parser("upload", help="upload all batches, or one with --batch")
    upload.add_argument("--batch", type=int, choices=range(1, BATCH_COUNT + 1))
    upload.add_argument("--name", help="new file name for --batch")
    wait = commands.add_parser("wait", help="wait for Snowpipe and the task graph")
    wait.add_argument("--rows", type=int, default=warehouse.EXPECTED["bronze_rows"])
    commands.add_parser("status", help="show counts, checks, pipe and task runs")
    commands.add_parser("model", help="train the readmission model inside Snowflake")
    commands.add_parser("suspend", help="stop the task graph")
    commands.add_parser("resume", help="start the task graph")
    args = parser.parse_args()

    if args.command == "convert":
        paths = convert.write_batches(convert.read_source(CSV_PATH), BATCH_DIR, BATCH_COUNT)
        print(f"wrote {len(paths)} files to {BATCH_DIR}")
        return

    settings = Settings.load()

    if args.command == "upload":
        from pipeline.upload import upload as send

        if args.name and not args.batch:
            parser.error("--name needs --batch")
        numbers = [args.batch] if args.batch else range(1, BATCH_COUNT + 1)
        for number in numbers:
            path = BATCH_DIR / f"encounters_{number:02d}.parquet"
            print("uploaded", send(settings, path, args.name))
        return

    admin = args.command in ("setup", "integrations")
    role = "ACCOUNTADMIN" if admin else warehouse.ADMIN_ROLE
    connection = warehouse.connect(settings, role)
    variables = settings.sql_variables()
    try:
        if args.command == "setup":
            warehouse.run_file(connection, "00_setup.sql", variables)
        elif args.command == "integrations":
            warehouse.run_file(connection, "01_integrations.sql", variables)
            for name in ("READMIT_STORAGE", "READMIT_QUEUE"):
                kind = "STORAGE" if name == "READMIT_STORAGE" else "NOTIFICATION"
                for row in warehouse.fetch(connection, f"DESC {kind} INTEGRATION {name}"):
                    if row["property"] in ("AZURE_CONSENT_URL", "AZURE_MULTI_TENANT_APP_NAME"):
                        print(f"{name} {row['property']}:\n  {row['property_value']}")
        elif args.command == "deploy":
            for name in DEPLOY_FILES:
                warehouse.run_file(connection, name, variables)
        elif args.command == "wait":
            warehouse.wait_for_load(connection, args.rows)
        elif args.command == "status":
            raise SystemExit(0 if warehouse.print_status(connection) else 1)
        elif args.command == "model":
            # Same scikit-learn version as the local tests, so results are comparable.
            warehouse.run_file(connection, "06_model.sql", {"SKLEARN_VERSION": sklearn.__version__})
            result = warehouse.fetch(connection, "CALL ML.TRAIN_READMISSION()")[0]
            print(json.dumps(json.loads(next(iter(result.values()))), indent=2))
        elif args.command == "suspend":
            connection.cursor().execute("ALTER TASK PIPELINE.LOAD_SILVER SUSPEND")
            print("LOAD_SILVER suspended")
        elif args.command == "resume":
            connection.cursor().execute(
                "SELECT SYSTEM$TASK_DEPENDENTS_ENABLE('PIPELINE.LOAD_SILVER')"
            )
            print("task graph resumed")
    finally:
        connection.close()


if __name__ == "__main__":
    main()

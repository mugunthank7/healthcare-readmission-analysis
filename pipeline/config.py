"""Settings read from the environment or a gitignored .env file."""

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent.parent
CSV_PATH = ROOT / "diabetic_data.csv"
BATCH_DIR = ROOT / "data" / "batches"
SQL_DIR = ROOT / "sql"
BATCH_COUNT = 10

ADMIN_ROLE = "READMIT_ADMIN"
DATABASE = "READMISSION"
WAREHOUSE = "READMIT_WH"


@dataclass(frozen=True)
class Settings:
    snowflake_account: str
    snowflake_user: str
    private_key_path: Path
    azure_tenant_id: str
    storage_account: str
    container: str
    queue: str

    @classmethod
    def load(cls) -> "Settings":
        load_dotenv(ROOT / ".env")
        names = {
            "snowflake_account": "SNOWFLAKE_ACCOUNT",
            "snowflake_user": "SNOWFLAKE_USER",
            "private_key_path": "SNOWFLAKE_PRIVATE_KEY_PATH",
            "azure_tenant_id": "AZURE_TENANT_ID",
            "storage_account": "AZURE_STORAGE_ACCOUNT",
            "container": "AZURE_CONTAINER",
            "queue": "AZURE_QUEUE",
        }
        missing = [env for env in names.values() if not os.environ.get(env)]
        if missing:
            raise SystemExit(f"Missing settings in .env: {', '.join(missing)}")
        values = {field: os.environ[env] for field, env in names.items()}
        values["private_key_path"] = Path(values["private_key_path"]).expanduser()
        return cls(**values)

    def sql_variables(self) -> dict[str, str]:
        return {
            "SNOWFLAKE_USER": self.snowflake_user,
            "AZURE_TENANT_ID": self.azure_tenant_id,
            "AZURE_STORAGE_ACCOUNT": self.storage_account,
            "AZURE_CONTAINER": self.container,
            "AZURE_QUEUE": self.queue,
        }

"""Upload Parquet batches to ADLS Gen2 with the caller's own az login."""

from pathlib import Path

from azure.identity import AzureCliCredential
from azure.storage.blob import BlobServiceClient

from pipeline.config import Settings


def upload(settings: Settings, path: Path, name: str | None = None) -> str:
    service = BlobServiceClient(
        f"https://{settings.storage_account}.blob.core.windows.net",
        credential=AzureCliCredential(tenant_id=settings.azure_tenant_id),
    )
    blob_name = f"raw/{name or path.name}"
    # No overwrite: Snowpipe remembers file names, so a reused name would be ignored silently.
    with path.open("rb") as data:
        service.get_blob_client(settings.container, blob_name).upload_blob(data, overwrite=False)
    return blob_name

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "this" {
  name     = "rg-healthcare-readmission"
  location = var.location
  tags     = var.tags
}

# ADLS Gen2 is a storage account with the hierarchical namespace turned on.
resource "azurerm_storage_account" "lake" {
  name                            = var.storage_account_name
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  account_kind                    = "StorageV2"
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  tags                            = var.tags
}

resource "azurerm_storage_container" "encounters" {
  name                  = "encounters"
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}

resource "azurerm_storage_queue" "snowpipe" {
  name               = "snowpipe-events"
  storage_account_id = azurerm_storage_account.lake.id
}

# Lets the person who runs Terraform upload batches with their own az login.
resource "azurerm_role_assignment" "uploader" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_eventgrid_system_topic" "lake" {
  name                = "egst-readmission-lake"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  source_resource_id  = azurerm_storage_account.lake.id
  topic_type          = "Microsoft.Storage.StorageAccounts"
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }
}

# Account keys are disabled, so Event Grid writes to the queue with its own identity.
resource "azurerm_role_assignment" "event_sender" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Queue Data Message Sender"
  principal_id         = azurerm_eventgrid_system_topic.lake.identity[0].principal_id
}

# One queue message per finished Parquet file. Snowpipe reads this queue.
resource "azurerm_eventgrid_system_topic_event_subscription" "snowpipe" {
  name                 = "snowpipe-blob-created"
  resource_group_name  = azurerm_resource_group.this.name
  system_topic         = azurerm_eventgrid_system_topic.lake.name
  included_event_types = ["Microsoft.Storage.BlobCreated"]
  depends_on           = [azurerm_role_assignment.event_sender]

  delivery_identity {
    type = "SystemAssigned"
  }

  storage_queue_endpoint {
    storage_account_id = azurerm_storage_account.lake.id
    queue_name         = azurerm_storage_queue.snowpipe.name
  }

  subject_filter {
    subject_begins_with = "/blobServices/default/containers/${azurerm_storage_container.encounters.name}/"
    subject_ends_with   = ".parquet"
  }

  # Only fire once a file is completely written.
  advanced_filter {
    string_in {
      key    = "data.api"
      values = ["CopyBlob", "PutBlob", "PutBlockList", "FlushWithClose", "SftpCommit"]
    }
  }
}

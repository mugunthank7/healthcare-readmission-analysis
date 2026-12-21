output "tenant_id" {
  value = data.azurerm_client_config.current.tenant_id
}

output "storage_account_name" {
  value = azurerm_storage_account.lake.name
}

output "storage_account_id" {
  description = "Scope for the two role assignments given to Snowflake."
  value       = azurerm_storage_account.lake.id
}

output "container_name" {
  value = azurerm_storage_container.encounters.name
}

output "queue_name" {
  value = azurerm_storage_queue.snowpipe.name
}

terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # Uploads authenticate with Entra ID, so Terraform should too.
  storage_use_azuread = true

  # Register only what this project uses.
  resource_provider_registrations = "none"
  resource_providers_to_register  = ["Microsoft.EventGrid", "Microsoft.Storage"]

  features {}
}

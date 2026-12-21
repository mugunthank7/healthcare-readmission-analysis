variable "subscription_id" {
  description = "Azure subscription that will hold the project."
  type        = string
}

variable "location" {
  description = "Azure region. Keep it the same as the Snowflake account to avoid egress charges."
  type        = string
  default     = "southcentralus"
}

variable "storage_account_name" {
  description = "Globally unique storage account name: 3 to 24 lowercase letters and digits."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "Use 3 to 24 lowercase letters and digits."
  }
}

variable "tags" {
  description = "Tags applied to every resource that supports them."
  type        = map(string)
  default     = { project = "healthcare-readmission" }
}

terraform {
  required_providers {
    anthropic = {
      source  = "anthropics/anthropic"
      version = "~> 0.2.0"
    }
  }
}

variable "organization_id" {
  type = string
}

# Pins this configuration to one organization. Every plan verifies
# that the credentials belong to it, and refuses to proceed otherwise.
provider "anthropic" {
  organization_id = var.organization_id
}
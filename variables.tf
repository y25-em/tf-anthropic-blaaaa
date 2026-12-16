variable "organization_id" {
  type = string
}

variable "dev_api_key" {
  type      = string
  sensitive = true
}

variable "dev_workspace_id" {
  type = string
}
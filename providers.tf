provider "anthropic" {
  alias           = "dev"
  organization_id = var.organization_id
  api_key         = var.dev_api_key
  workspace_id    = var.dev_workspace_id
}

provider "anthropic" {
  alias           = "admin"
  organization_id = var.organization_id
  profile         = "admin"
}
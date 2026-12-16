provider "anthropic" {
  alias           = "dev"
  organization_id = var.organization_id
  api_key         = var.dev_api_key
  workspace_id    = data.terraform_remote_state.bootstrap.outputs.dev_workspace_id
}

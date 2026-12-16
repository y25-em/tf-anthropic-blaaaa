# The workspace is the one created by bootstrap/. The provider stops if the API
# key does not belong to that workspace, which protects against a wrong key.
provider "anthropic" {
  alias           = "dev"
  organization_id = var.organization_id
  api_key         = var.dev_api_key
  workspace_id    = data.terraform_remote_state.bootstrap.outputs.dev_workspace_id
}

output "workspace_ids" {
  description = "IDs (wrkspc_...) of the four workspaces, keyed by environment name."
  value = {
    dev  = anthropic_workspace.dev.id
    stg  = anthropic_workspace.stg.id
    qual = anthropic_workspace.qual.id
    prd  = anthropic_workspace.prd.id
  }
}

output "dev_workspace_id" {
  description = "ID of the dev workspace. Read by the dev/ configuration through terraform_remote_state."
  value       = anthropic_workspace.dev.id
}

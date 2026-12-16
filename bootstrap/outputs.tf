output "workspace_ids" {
  value = {
    dev  = anthropic_workspace.dev.id
    stg  = anthropic_workspace.stg.id
    qual = anthropic_workspace.qual.id
    prd  = anthropic_workspace.prd.id
  }
}

output "dev_workspace_id" {
  value = anthropic_workspace.dev.id
}

output "workspace_ids" {
  value = {
    dev  = anthropic_workspace.dev.id
    stg  = anthropic_workspace.stg.id
    qual = anthropic_workspace.qual.id
    prd  = anthropic_workspace.prd.id
  }
}

output "agent_id" {
  value = anthropic_beta_agent.dev.id
}

output "environment_id" {
  value = anthropic_beta_environment.dev.id
}
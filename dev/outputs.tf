output "workspace_id" {
  description = "ID of the workspace this configuration acts in (read from the bootstrap/ state)."
  value       = data.terraform_remote_state.bootstrap.outputs.dev_workspace_id
}

output "agent_id" {
  description = "ID of the dev Managed Agent."
  value       = anthropic_beta_agent.dev.id
}

output "environment_id" {
  description = "ID of the dev Cloud Environment."
  value       = anthropic_beta_environment.dev.id
}

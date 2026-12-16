variable "organization_id" {
  type        = string
  description = "UUID of the Anthropic organization (Claude Console > Organization settings, or the output of `ant auth status`). Must be the same organization as in bootstrap/."
}

variable "dev_api_key" {
  type        = string
  sensitive   = true
  description = "API key scoped to the dev workspace, created by hand in the Claude Console after bootstrap/ has been applied. Never commit it."
}

variable "deletion_protection" {
  type        = bool
  default     = true
  description = "Value of deletion_protection on the agent, the environment, the skill, and the vault. Keep true. Pass -var=\"deletion_protection=false\" to apply and then destroy the lab (see README.md, section \"Destroying the lab\")."
}

variable "organization_id" {
  type        = string
  description = "UUID of the Anthropic organization to manage (Claude Console > Organization settings, or the output of `ant auth status`). The provider stops if the admin credentials belong to another organization."
}

variable "deletion_protection" {
  type        = bool
  default     = true
  description = "Value of deletion_protection on every workspace. Keep true. Pass -var=\"deletion_protection=false\" to apply and then destroy the lab (see README.md, section \"Détruire le laboratoire\")."
}

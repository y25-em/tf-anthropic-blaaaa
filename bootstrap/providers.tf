provider "anthropic" {
  alias           = "admin"
  organization_id = var.organization_id
  profile         = "admin"
}

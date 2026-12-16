resource "anthropic_beta_vault" "ant-tf-lab" {
  provider = anthropic.dev

  display_name        = "ant-tf-lab-secrets"
  metadata            = local.metadata
  deletion_protection = var.deletion_protection
}

resource "anthropic_beta_vault_credential" "test" {
  provider = anthropic.dev

  vault_id     = anthropic_beta_vault.ant-tf-lab.id
  display_name = "terraform-test-credential"

  auth = {
    static_bearer = {
      token_wo         = "fake-test-token-not-valid"
      token_wo_version = 1
      mcp_server_url   = "https://example.com/mcp"
    }
  }

  metadata = {
    purpose = "terraform-provider-test"
  }
}

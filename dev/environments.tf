resource "anthropic_beta_environment" "dev" {
  provider            = anthropic.dev
  name                = "ant-tf-lab-dev-env"
  description         = "Cloud sandbox for the ant-tf-lab dev agent. Limited networking: package managers and a short list of documentation hosts only."
  metadata            = local.metadata
  deletion_protection = var.deletion_protection

  config = {
    cloud = {
      networking = {
        limited = {
          allow_package_managers = true
          allowed_hosts = [
            "registry.terraform.io",
            "developer.hashicorp.com",
            "github.com",
            "platform.claude.com"
          ]
        }
      }
    }
  }
}

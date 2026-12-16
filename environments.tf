resource "anthropic_beta_environment" "dev" {
  provider    = anthropic.dev
  name        = "ant-tf-lab-dev-env"
  description = "Development environment for ant-tf-lab"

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
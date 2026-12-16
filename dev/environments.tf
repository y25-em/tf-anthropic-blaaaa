resource "anthropic_beta_environment" "dev" {
  provider            = anthropic.dev
  name                = "ant-tf-lab-dev-env"
  description         = "Python code review sandbox for the dev Code Assistant. Limited networking, package installation enabled."
  metadata            = local.metadata
  deletion_protection = var.deletion_protection

  config = {
    cloud = {
      networking = {
        limited = {
          allow_package_managers = true
          allowed_hosts = [
            "github.com",
            "codeload.github.com",
          ]
        }
      }
      packages = {
        apt = ["git"]
        pip = [
          "bandit==1.9.4",
          "mypy==2.5.0",
          "pip-audit==2.10.1",
          "pytest==9.2.0",
          "pytest-cov==7.1.0",
          "pytest-timeout==2.4.0",
          "ruff==0.17.7",
          "uv==0.13.16",
        ]
      }
    }
  }
}

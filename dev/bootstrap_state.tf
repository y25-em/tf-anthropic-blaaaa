# Reads the outputs of the bootstrap/ configuration from its local state file.
# Only outputs are exposed; bootstrap/ must have been applied first.
data "terraform_remote_state" "bootstrap" {
  backend = "local"

  config = {
    path = "${path.module}/../bootstrap/terraform.tfstate"
  }
}

resource "anthropic_workspace" "dev" {
  provider            = anthropic.admin
  name                = "dev"
  display_color       = "#00ff48"
  deletion_protection = var.deletion_protection

  tags = {
    project    = "ant-tf-lab"
    env        = "development"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "stg" {
  provider            = anthropic.admin
  name                = "stg"
  display_color       = "#ff9900"
  deletion_protection = var.deletion_protection

  tags = {
    project    = "ant-tf-lab"
    env        = "staging"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "qual" {
  provider            = anthropic.admin
  name                = "qual"
  display_color       = "#ae00ff"
  deletion_protection = var.deletion_protection

  tags = {
    project    = "ant-tf-lab"
    env        = "quality"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "prd" {
  provider            = anthropic.admin
  name                = "prd"
  display_color       = "#ff0000"
  deletion_protection = var.deletion_protection

  tags = {
    project    = "ant-tf-lab"
    env        = "production"
    team       = "platform"
    managed_by = "terraform"
  }

  # Second safety net, on top of deletion_protection: Terraform itself rejects
  # any plan that would destroy or replace this workspace. To destroy the lab,
  # change this value to false first (see README.md, section "Détruire le laboratoire").
  lifecycle {
    prevent_destroy = true
  }
}

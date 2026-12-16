resource "anthropic_workspace" "dev" {
  provider      = anthropic.admin
  name          = "dev"
  display_color = "#00ff48"

  tags = {
    project    = "ant-tf-lab"
    env        = "development"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "stg" {
  provider      = anthropic.admin
  name          = "stg"
  display_color = "#ff9900"

  tags = {
    project    = "ant-tf-lab"
    env        = "staging"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "qual" {
  provider      = anthropic.admin
  name          = "qual"
  display_color = "#ae00ff"

  tags = {
    project    = "ant-tf-lab"
    env        = "quality"
    team       = "platform"
    managed_by = "terraform"
  }
}

resource "anthropic_workspace" "prd" {
  provider      = anthropic.admin
  name          = "prd"
  display_color = "#ff0000"

  tags = {
    project    = "ant-tf-lab"
    env        = "production"
    team       = "platform"
    managed_by = "terraform"
  }
}
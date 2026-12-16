resource "anthropic_workspace" "dev" {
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
  name          = "prd"
  display_color = "#ff0000"

  tags = {
    project    = "ant-tf-lab"
    env        = "production"
    team       = "platform"
    managed_by = "terraform"
  }
}
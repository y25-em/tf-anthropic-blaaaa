locals {
  # Same keys and values as the tags of the dev workspace (bootstrap/workspaces.tf).
  # Agents and environments have "metadata" instead of "tags".
  metadata = {
    project    = "ant-tf-lab"
    env        = "development"
    team       = "platform"
    managed_by = "terraform"
  }
}

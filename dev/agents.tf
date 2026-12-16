resource "anthropic_beta_agent" "dev" {
  provider            = anthropic.dev
  name                = "ant-tf-lab-dev-assistant"
  description         = "Technical assistant for Terraform and cloud infrastructure questions (ant-tf-lab, dev workspace)."
  metadata            = local.metadata
  deletion_protection = var.deletion_protection

  model = {
    id = "claude-sonnet-5-5"
    effort = {
      medium = {}
    }
  }

  system = "You are a technical assistant specialized in Terraform and cloud infrastructure."

  tools = [
    {
      agent_toolset_20260401 = {
        # Explicit value of the provider default (always_allow), so that the
        # behaviour of the built-in tools is visible in the configuration.
        default_config = {
          permission_policy = { always_allow = {} }
        }

        configs = [
          { web_search = { enabled = false } },
          { web_fetch = { enabled = false } }
        ]
      }
    }
  ]
}

resource "anthropic_beta_agent" "dev" {
  provider    = anthropic.dev
  name        = "ant-tf-lab-dev-assistant"
  description = "Blaaaa"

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
        configs = [
          { web_search = { enabled = false } },
          { web_fetch = { enabled = false } }
        ]
      }
    }
  ]
}
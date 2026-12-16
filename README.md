# tf-anthropic-blaaaa

Terraform lab for experimenting with the
[`anthropics/anthropic`](https://registry.terraform.io/providers/anthropics/anthropic/0.2.0/docs)
provider. It creates four Anthropic workspaces and a Python code review setup in `dev`.

## Architecture and resources

Two Terraform roots use separate identities and local state:

| Root | Provider alias | Authentication | Manages |
|---|---|---|---|
| [bootstrap/](./bootstrap/) | `anthropic.admin` | `ant` profile `admin`, with `org:admin` scope | Four workspaces |
| [dev/](./dev/) | `anthropic.dev` | Workspace API key from `dev_api_key` | Agent, environment, skill, vault and credential |

Every Anthropic resource explicitly selects its alias. Both providers use `organization_id`;
the dev provider also checks the workspace against `dev_workspace_id`, read automatically
from [bootstrap/terraform.tfstate](./bootstrap/terraform.tfstate) through
[`terraform_remote_state`](./dev/bootstrap_state.tf). No workspace ID needs copying.
Apply bootstrap before dev; destroy in the reverse order.

Both roots require Terraform **>= 1.11** and provider **~> 0.2.0**. Their committed
lock files select **0.2.0**; keep them for reproducibility. The dev resources use beta APIs,
so review the provider changelog before upgrading.

### Created resources

| Root | Terraform resource | Name / purpose |
|---|---|---|
| bootstrap | `anthropic_workspace.dev` | `dev` |
| bootstrap | `anthropic_workspace.stg` | `stg` |
| bootstrap | `anthropic_workspace.qual` | `qual` |
| bootstrap | `anthropic_workspace.prd` | `prd`, with additional `prevent_destroy` protection |
| dev | `anthropic_beta_agent.dev` | `ant-tf-lab-dev-assistant`: Python code review Managed Agent |
| dev | `anthropic_beta_environment.dev` | `ant-tf-lab-dev-env`: Cloud Environment with pinned Python review tools and Git |
| dev | `anthropic_beta_skill.code_review` | `code-review`, uploaded from [SKILL.md](./dev/skills/code-review/SKILL.md) and attached to the agent |
| dev | `anthropic_beta_vault.ant-tf-lab` | `ant-tf-lab-secrets`: vault |
| dev | `anthropic_beta_vault_credential.test` | `terraform-test-credential`: test credential in that vault |

The [agent](./dev/agents.tf) uses `claude-sonnet-5-5` with `medium` effort.
Its prompt requests read-only reviews; `read`, `glob`, `grep` and `bash` run without
confirmation, while `edit`, `write`, `web_search` and `web_fetch` are disabled.
The [environment](./dev/environments.tf) allows package managers plus `github.com`
and `codeload.github.com`. Shell commands and tests can still execute untrusted code.

The [vault credential](./dev/vaults.tf) uses `static_bearer` with the deliberately invalid
`token_wo = "fake-test-token-not-valid"`, `token_wo_version = 1`, and
`mcp_server_url = "https://example.com/mcp"`.

## Setup and authentication

Install [Terraform >= 1.11](https://developer.hashicorp.com/terraform/install)
and the [`ant` CLI](https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart#installation)
(`brew install anthropics/tap/ant` on macOS). You need an Anthropic organization
administrator account with access to Claude Managed Agents.

Run all commands below from the repository root.

1. Authenticate the bootstrap identity:

   ```bash
   ant auth login --profile admin --scope org:admin
   ant auth status
   ```

   The provider explicitly uses the `admin` profile, ignoring other credentials in
   the environment.

2. Create the shared variables file:

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

   Set `organization_id` from the Console's organization settings or `ant auth status`.
   Leave `dev_api_key` empty until bootstrap has created the dev workspace.
   The optional `deletion_protection` variable defaults to `true` in both roots.

3. After bootstrap, create an API key **scoped to the dev workspace** in the
   [Claude Console](https://platform.claude.com/) and set `dev_api_key` in
   [terraform.tfvars](./terraform.tfvars).

Bootstrap warns about the undeclared `dev_api_key` in the shared file; that warning
is expected.

## Deploying

### 1. Bootstrap the workspaces

```bash
terraform -chdir=bootstrap init
terraform -chdir=bootstrap plan  -var-file=../terraform.tfvars
terraform -chdir=bootstrap apply -var-file=../terraform.tfvars
```

Outputs are `workspace_ids` and
`dev_workspace_id`.

### 2. Create the dev resources

Create the dev API key and fill in `dev_api_key` as described above, then run:

```bash
terraform -chdir=dev init
terraform -chdir=dev plan  -var-file=../terraform.tfvars
terraform -chdir=dev apply -var-file=../terraform.tfvars
```

Outputs are `workspace_id`, `agent_id` and `environment_id`.

## Destroying the lab

`deletion_protection` defaults to `true` on all four workspaces, the agent,
environment, skill and vault. The vault credential has **no deletion-protection
setting**. Protection blocks deletion or replacement and is read from state:
apply `false` first, then destroy. Passing `false` only to `destroy` is not enough.
The `prd` workspace also has Terraform's `lifecycle { prevent_destroy = true }`.

Destruction permanently archives the workspaces and agent, deletes the environment,
vault and credential, and deletes the skill with all its versions.
Keep both authentication identities and local states available until their
respective destruction steps finish.

1. **Destroy dev first.** Review the first apply: it should only disable protection.
   Stop if it proposes unrelated changes.

   ```bash
   terraform -chdir=dev apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
   terraform -chdir=dev destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
   ```

2. **Destroy bootstrap.** Temporarily change only `prd`'s `prevent_destroy` to
   `false` in [bootstrap/workspaces.tf](./bootstrap/workspaces.tf), then run:

   ```bash
   terraform -chdir=bootstrap apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
   terraform -chdir=bootstrap destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
   ```

   Again, the apply should only disable protection. Afterwards, restore
   `prevent_destroy = true` without discarding other edits. Keep
   `deletion_protection` true (or omitted) in the shared variables file before rebuilding.

3. Remove the old `dev_api_key` value from [terraform.tfvars](./terraform.tfvars).
   Archiving its workspace invalidates the workspace key. Retain state backups
   securely; backups can still contain pre-destruction resource data.

## References

- [Provider getting started](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform)
- [Authentication](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/authentication)
- [Provider behavior and deletion protection](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/behavior)
- [Provider 0.2.0 resource reference](https://registry.terraform.io/providers/anthropics/anthropic/0.2.0/docs)
- [Provider repository and changelog](https://github.com/anthropics/terraform-provider-anthropic)

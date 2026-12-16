# tf-anthropic-blaaaa

Terraform lab that manages the Anthropic (Claude) platform using the official
[`anthropics/anthropic`](https://registry.terraform.io/providers/anthropics/anthropic/latest/docs) provider.

It creates four Anthropic **workspaces**, then a Python code review **Managed Agent**, its **Cloud Environment**,
and its **skill** in the `dev` workspace. The project is deliberately small and explicit: it is intended for learning and
experimentation, not for managing production infrastructure.

> **Beta provider.** Resources and their arguments may change between versions.
> This repository is pinned to the `0.2.0` series (see [Limitations and precautions](#limitations-and-precautions)).

## Table of contents

1. [Terminology](#terminology)
2. [Architecture](#architecture)
3. [Created resources](#created-resources)
4. [Providers and aliases](#providers-and-aliases)
5. [Prerequisites and installation](#prerequisites-and-installation)
6. [Anthropic authentication](#anthropic-authentication)
7. [Variables and secrets](#variables-and-secrets)
8. [Local state files](#local-state-files)
9. [Procedure: bootstrap then dev](#procedure-bootstrap-then-dev)
10. [Rebuilding the lab from scratch](#rebuilding-the-lab-from-scratch)
11. [Deletion protection](#deletion-protection)
12. [Destroying the lab](#destroying-the-lab)
13. [Migrating from the old flat structure](#migrating-from-the-old-flat-structure)
14. [Limitations and precautions](#limitations-and-precautions)
15. [Troubleshooting](#troubleshooting)
16. [Quality checks](#quality-checks)
17. [References](#references)

## Terminology

| Term | Meaning |
|---|---|
| **Provider** | Plugin that lets Terraform communicate with a service (here, the Anthropic API). |
| **Provider alias** | Name assigned to a specific provider configuration. Here, `admin` and `dev` are two different "identities" of the same provider. |
| **State** | File where Terraform records the resources it has created. Without it, Terraform no longer knows what it manages. |
| **Anthropic workspace** | Isolated space within an Anthropic organization (API keys, agents, limits). Not to be confused with *Terraform workspaces*, which are not used here. |
| **Managed Agent** | Claude agent hosted by Anthropic: a model, a system prompt, and tools. |
| **Cloud Environment** | Isolated container in which the agent's tools run. |
| **Skill** | Versioned set of instructions (a `SKILL.md` file) that the agent loads when a task matches its description. |
| **`ant` profile** | Connection configuration saved by the `ant` CLI (`ant auth login`). |
| **Deletion protection** | Provider safeguard: it refuses to destroy or replace a resource while this protection is enabled. |

## Architecture

The project contains **two independent Terraform configurations**, each with its own state:

```
bootstrap/  ──apply──▶  4 workspaces  ──(local state read by dev/)──▶  dev/  ──apply──▶  agent + environment + skill
(admin profile)                                                      (dev workspace API key)
```

**Why two configurations?** The provider authenticates *before* planning, and the credentials used
determine which workspace it operates in. A single `apply` therefore cannot both create the `dev`
workspace and create an agent in it. The official documentation recommends exactly this split
into two configurations ("Use a workspace that Terraform creates").

### Directory structure

```
.
├── README.md
├── .gitignore
├── terraform.tfvars.example     # shared variables file template (no secrets)
├── terraform.tfvars             # YOUR actual file: ignored by Git, never committed
├── bootstrap/                   # configuration #1: the organization
│   ├── .terraform.lock.hcl      # exact provider version (commit this file)
│   ├── main.tf                  # Terraform and provider versions
│   ├── providers.tf             # anthropic provider, "admin" alias
│   ├── variables.tf             # organization_id, deletion_protection
│   ├── workspaces.tf            # the four workspaces
│   └── outputs.tf               # workspace IDs
└── dev/                         # configuration #2: the contents of the dev workspace
    ├── .terraform.lock.hcl
    ├── main.tf                  # Terraform and provider versions
    ├── providers.tf             # anthropic provider, "dev" alias
    ├── bootstrap_state.tf       # reads the dev workspace ID from the bootstrap/ state
    ├── variables.tf             # organization_id, dev_api_key, deletion_protection
    ├── locals.tf                # shared metadata
    ├── agents.tf                # the Managed Agent
    ├── environments.tf          # the Cloud Environment
    ├── skills.tf                # the code-review skill (uploads skills/code-review/)
    ├── skills/code-review/SKILL.md  # review method, allowed commands, report format
    └── outputs.tf               # agent and environment IDs
```

### How dev/ finds the workspace created by bootstrap/

`dev/bootstrap_state.tf` uses the `terraform_remote_state` data source (`local` backend) to
read the **outputs** from `bootstrap/terraform.tfstate`. The `dev` provider therefore automatically
receives the `workspace_id` of the workspace created by `bootstrap/`. As a result:

- No IDs need to be copied manually, even after rebuilding the lab.
- The old `dev_workspace_id` variable no longer exists: if your `terraform.tfvars` still contains it,
  its value is **ignored** (Terraform displays a warning; this is expected).
- The order is fixed: `bootstrap/` first, then `dev/` (and the reverse when destroying resources).

## Created resources

### bootstrap/ (provider `anthropic.admin`)

| Terraform resource | Anthropic name | Role |
|---|---|---|
| `anthropic_workspace.dev` | `dev` | Development workspace (color `#00ff48`) |
| `anthropic_workspace.stg` | `stg` | Staging workspace (`#ff9900`) |
| `anthropic_workspace.qual` | `qual` | Quality assurance workspace (`#ae00ff`) |
| `anthropic_workspace.prd` | `prd` | Production workspace (`#ff0000`), also protected by `prevent_destroy` |

Each workspace has the `project`, `env`, `team`, and `managed_by` tags.

### dev/ (provider `anthropic.dev`)

| Terraform resource | Anthropic name | Role |
|---|---|---|
| `anthropic_beta_environment.dev` | `ant-tf-lab-dev-env` | Python code review sandbox, **limited** network: package managers allowed + 2 hosts (`github.com`, `codeload.github.com`); pinned review tools (`ruff`, `mypy`, `bandit`, `pip-audit`, `pytest`, `pytest-cov`, `pytest-timeout`, `uv`) and `git` |
| `anthropic_beta_skill.code_review` | `code-review` | Python code review skill uploaded from `dev/skills/code-review/` |
| `anthropic_beta_agent.dev` | `ant-tf-lab-dev-assistant` | Model `claude-sonnet-5-5`, `medium` effort, read-only "Python code review assistant" system prompt, `code-review` skill attached. Tools: `read`, `glob`, `grep`, and `bash` run without confirmation; `edit`, `write`, `web_search`, and `web_fetch` are **disabled** (see [Limitations and precautions](#limitations-and-precautions)) |

The agent and environment have `metadata` with the same keys and values as the `dev` workspace tags
(these two resources use a `metadata` argument rather than `tags`).

## Providers and aliases

The provider is declared in each directory's `main.tf`:

```hcl
required_providers {
  anthropic = {
    source  = "anthropics/anthropic"
    version = "~> 0.2.0"   # 0.2.x only
  }
}
```

| Directory | Alias | Authentication | Used by |
|---|---|---|---|
| `bootstrap/` | `anthropic.admin` | `ant` profile named `admin` (organization credentials) | the 4 workspaces |
| `dev/` | `anthropic.dev` | dev workspace API key + `workspace_id` read from bootstrap | the agent, environment, and skill |

There is **no default provider**: each resource explicitly specifies its provider
(`provider = anthropic.admin` or `provider = anthropic.dev`). This is intentional, so that no resource
can accidentally use the wrong identity.

The `.terraform.lock.hcl` file pins the exact provider version and its hashes. It is committed
in both directories; do not delete it.

## Prerequisites and installation

- **Terraform ≥ 1.11** — [installation](https://developer.hashicorp.com/terraform/install). Check: `terraform version`.
- **`ant` CLI** (for admin authentication) — [installation guide](https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart#installation).
  Example on macOS: `brew install anthropics/tap/ant`. Check: `ant --version`.
- An **administrator** account for the Anthropic organization, with access to Claude Managed Agents.
- Git.

## Anthropic authentication

Two identities are used, one per configuration.

### 1. Admin identity (bootstrap/)

This identity creates the workspaces, which requires organization administrator permissions:

```bash
ant auth login --profile admin --scope org:admin
ant auth status          # displays the organization ID, among other details
```

The `admin` provider is configured with `profile = "admin"`: it only uses this profile and **ignores**
`ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, even if they are set in your shell.

### 2. Dev workspace API key (dev/)

Terraform does not create this key: after applying `bootstrap/`, create it manually in the
[Claude Console](https://platform.claude.com/), **in the `dev` workspace**, then put it in
`terraform.tfvars` (the `dev_api_key` variable, see below). A workspace-scoped key is the recommended
least-privilege approach: if it leaks, only that workspace is affected.

The `dev` provider checks that the key belongs to the expected workspace and organization;
otherwise, it stops with an error.

## Variables and secrets

A **single** variables file at the repository root is shared by both configurations:
`terraform.tfvars` (ignored by Git). Start from the template:

```bash
cp terraform.tfvars.example terraform.tfvars    # then fill in the values
```

| Variable | bootstrap/ | dev/ | Description |
|---|:-:|:-:|---|
| `organization_id` | ✔ | ✔ | Organization UUID (Console > Organization settings, or `ant auth status`) |
| `dev_api_key` | — | ✔ | Dev workspace API key, **sensitive** |
| `deletion_protection` | ✔ | ✔ | Defaults to `true`; set to `false` only to destroy resources (see below) |

Each command receives the file through `-var-file=../terraform.tfvars`. Terraform loads this file
*as is* in each directory: a variable that a configuration does not declare (for example,
`dev_api_key` in `bootstrap/`) is ignored with a harmless **warning** (`Value for undeclared
variable`). Add `-compact-warnings` to shorten it.

Rules for secrets:

- No secrets in version-controlled files. `*.tfvars`, `*.tfstate`, and plans are listed in `.gitignore`.
- Never put a key in a `provider` block or a `.tf` file: everything in those files ends up in
  plan files.
- A saved plan file (`terraform plan -out=...`) contains variable values, including secrets,
  in plain text. It is ignored by Git; delete it after use.
- The state does not contain provider configuration, but it does contain resource configuration
  (system prompt, etc.) in plain text. Treat it as confidential.

## Local state files

There is **no remote backend**. Each configuration keeps its state in its own directory:

```
bootstrap/terraform.tfstate     # workspaces
dev/terraform.tfstate           # agent + environment + skill
```

- These files are ignored by Git (`*.tfstate`, `*.tfstate.*`). **Back them up** (outside the repository):
  if they are lost, Terraform no longer knows it created these resources and would try to recreate them.
- `dev/` reads `bootstrap/terraform.tfstate` without modifying it; do not move this file.
- Only one operator at a time: local state has no shared lock.

## Procedure: bootstrap then dev

Run all commands **from the repository root**. `-chdir=<directory>` tells Terraform
which configuration to work in (equivalent to `cd <directory>`, with the `../terraform.tfvars` path
then relative to that directory).

### Step 1 — bootstrap/: create the workspaces

```bash
terraform -chdir=bootstrap init                                   # downloads the provider (lock file version)
terraform -chdir=bootstrap validate                               # checks syntax
terraform -chdir=bootstrap plan  -var-file=../terraform.tfvars      # shows what will be created: 4 workspaces
terraform -chdir=bootstrap apply -var-file=../terraform.tfvars      # creates them (prompts for "yes")
terraform -chdir=bootstrap output                                 # displays workspace_ids and dev_workspace_id
```

### Step 2 — manually create the dev workspace API key

In the Claude Console, open the `dev` workspace, create an API key, and copy it into
`terraform.tfvars` (`dev_api_key = "..."`). Do not paste it anywhere else.

### Step 3 — dev/: create the environment and agent

```bash
terraform -chdir=dev init
terraform -chdir=dev validate
terraform -chdir=dev plan  -var-file=../terraform.tfvars             # 3 resources: environment + skill + agent
terraform -chdir=dev apply -var-file=../terraform.tfvars
terraform -chdir=dev output
```

`plan` does not write anything: it lists the proposed changes. `apply` executes them. Always review the plan.

### Step 4 — verification

Run `plan` again in each directory: it should display `No changes`. If not, do not move on
until you understand why.

## Rebuilding the lab from scratch

Starting from a fresh clone, with no existing resources:

1. Install Terraform ≥ 1.11 and the `ant` CLI ([prerequisites](#prerequisites-and-installation)).
2. Run `git clone` for the repository, then `cp terraform.tfvars.example terraform.tfvars`.
3. Run `ant auth login --profile admin --scope org:admin`, then note the organization ID
   (`ant auth status`) and put it in `organization_id`.
4. Follow [step 1](#step-1--bootstrap-create-the-workspaces) (bootstrap).
5. Create the `dev` workspace API key in the Console and put it in `dev_api_key`
   ([step 2](#step-2--manually-create-the-dev-workspace-api-key)).
6. Follow [step 3](#step-3--dev-create-the-environment-and-agent) (dev).
7. Verify with `plan` ([step 4](#step-4--verification)).

To **destroy and rebuild** an existing lab: follow [Destroying the lab](#destroying-the-lab),
then steps 1 through 4 of the procedure above (create a new API key, since the old workspace is archived).

## Deletion protection

Two independent safeguards:

1. **`deletion_protection`** (provider-specific). Available on `anthropic_workspace`,
   `anthropic_beta_agent`, `anthropic_beta_environment`, and `anthropic_beta_skill`. While it is `true`, the provider refuses to
   destroy or **replace** the resource. It is read from the *state*: a single `apply` cannot
   disable it *and* destroy the resource. It defaults to `true`; this project sets it explicitly
   on every resource through the `deletion_protection` variable (default: `true`).
2. **`lifecycle { prevent_destroy = true }`** (Terraform-specific), only on the `prd`
   workspace. Terraform rejects any plan that would destroy or replace this resource, which also blocks
   a full `terraform destroy` of `bootstrap/`. This argument must be a literal value (not a
   variable), so it must be changed in the file.

An accidental `destroy` is therefore blocked. The intentional destruction procedure is described below.

## Destroying the lab

The principle: remove the protections, then destroy resources **in reverse creation order**
(`dev/` before `bootstrap/`), because `dev/` needs the state and workspace from `bootstrap/`.

> Destroying a workspace or agent **archives it** (it is no longer usable); destroying an environment
> deletes it, and destroying the skill deletes every published version of it. Keep the dev workspace API key until the end of step A.

### A. dev/ (agent, environment, skill)

```bash
# 1. Disable protection (in-place update, nothing is destroyed). Review the plan:
#    the only changes should be deletion_protection: true -> false.
terraform -chdir=dev apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
# 2. Destroy
terraform -chdir=dev destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
```

### B. bootstrap/ (workspaces)

1. In `bootstrap/workspaces.tf`, in the `prd` resource, replace `prevent_destroy = true` with
   `prevent_destroy = false` (or remove the `lifecycle` block).
2. Run:

```bash
terraform -chdir=bootstrap apply   -var-file=../terraform.tfvars -var="deletion_protection=false"
terraform -chdir=bootstrap destroy -var-file=../terraform.tfvars -var="deletion_protection=false"
```

3. Restore protection in the file: `git restore bootstrap/workspaces.tf` (never commit it set to `false`).

### C. Cleanup

- Revoke the dev workspace API key in the Console and remove `dev_api_key` from `terraform.tfvars`.
- Once both `destroy` commands have completed, the `terraform.tfstate*` files contain no resources;
  you can delete them to start from scratch.

## Migrating from the old flat structure

Before the split, everything was at the root, with **a single state file at the root**
(`./terraform.tfstate`). The new code does not touch it and provides no state migration: the old
lab must be **destroyed using the old code, then rebuilt** using the new code.

Do this **before** merging the pull request (or from a clone/worktree of the last flat-structure commit,
`81ccdf8`), because after merging there are no `.tf` files left at the root:

1. In the old code, temporarily add `deletion_protection = false` to all 6 resources
   (4 `anthropic_workspace`, `anthropic_beta_agent`, `anthropic_beta_environment`).
2. Run `terraform apply` (review the plan: only protection changes), then `terraform destroy`.
3. Then remove the leftovers at the root: `terraform.tfstate*` and `.terraform/`.
4. Merge the PR, then follow [Rebuilding the lab from scratch](#rebuilding-the-lab-from-scratch).

In the old `terraform.tfvars`, the `dev_workspace_id` line is no longer needed (it is ignored).

## Limitations and precautions

- **Beta.** Arguments may change. In particular, version 0.2.0 converted some settings from strings
  to **objects**: `effort = { medium = {} }` (not `"medium"`),
  `permission_policy = { always_allow = {} }` (not `"always_allow"`). A documentation example
  written for 0.1.0 therefore will not work as is. Keep `~> 0.2.0` and read the
  [changelog](https://github.com/anthropics/terraform-provider-anthropic/blob/main/CHANGELOG.md) before
  upgrading; always commit `.terraform.lock.hcl`.
- **Every agent change publishes a new version** on the server (`version` attribute). Likewise, every
  change to `dev/skills/code-review/SKILL.md` publishes a new skill version on the next `apply`.
- **`destroy` archives** the workspaces and agent instead of deleting them. I have not been able to
  verify whether an archived workspace's name can be reused immediately when rebuilding: if creation
  fails because of the name, check the Console.
- **Limited networking also applies to the agent's web tools**: with limited networking, `web_search` and
  `web_fetch` can only reach hosts in `allowed_hosts` (package manager access does not count
  here). Both tools are disabled in the current agent configuration.
- **Tool permissions**: the agent runs unattended, so `bash` uses `always_allow`, and so do `read`,
  `glob`, and `grep`. `edit`, `write`, and the web tools are disabled, and any other tool falls back
  to the default `always_ask`. These settings do not override those configured at the *session* level.
- **`bash` without confirmation is not safe on its own.** The repository under review is untrusted, and
  running its tests runs its code. Limits come from the combination of the sandbox (limited networking:
  package registries and the hosts in `allowed_hosts`), the system prompt, and the skill. The skill installs
  dependencies from wheels only, never builds or installs the reviewed project, and does not run its task
  runners or scripts (`make`, `tox`, `nox`, `pre-commit`, `setup.py`). Package registries remain reachable:
  only review code you are allowed to run in this sandbox.
- **Local state**: no locking, no encryption, no sharing between people.
- **Credentials on the machine**: provisioners and other providers in a configuration can read
  credentials from your environment. Only run trusted code.
- **IDs** (`wrkspc_...`, agent, environment) change every time the lab is rebuilt.

## Troubleshooting

| Symptom | Likely cause | Solution |
|---|---|---|
| `Unable to find remote state` in `dev/` | `bootstrap/` has not been applied (or its state was moved) | Apply `bootstrap/` first; check that `bootstrap/terraform.tfstate` exists |
| `Unsupported attribute ... dev_workspace_id` in `dev/` | The bootstrap state exists but lacks this output (old version) | Run `terraform -chdir=bootstrap apply` again |
| The `dev` provider rejects the key | Key belongs to another workspace/organization, or has been revoked | Create a new key **in the dev workspace** |
| `Value for undeclared variable` | The shared `terraform.tfvars` contains variables this configuration does not declare | Expected, safe to ignore (`-compact-warnings`) |
| `destroy` stops because of protection | `deletion_protection` is still `true` in the state | Follow [Destroying the lab](#destroying-the-lab) |
| `prevent_destroy` blocks the plan | The `prd` workspace is protected by Terraform | Destruction step B.1 |
| `terraform plan` fails with a string value for `effort` or `permission_policy` | 0.1.0 syntax | Use the 0.2.0 object syntax |

## Quality checks

Commands that do not affect infrastructure:

```bash
terraform fmt -check -recursive        # formatting
terraform -chdir=bootstrap init && terraform -chdir=bootstrap validate
terraform -chdir=dev       init && terraform -chdir=dev       validate
```

## References

- [Terraform provider — getting started](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform)
- [Provider authentication](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/authentication)
- [Provider behavior (deletion protection, agents, workspaces)](https://platform.claude.com/docs/en/cli-sdks-libraries/sdks/terraform/behavior)
- [Provider documentation on the Registry](https://registry.terraform.io/providers/anthropics/anthropic/latest/docs)
- [Official provider repository](https://github.com/anthropics/terraform-provider-anthropic)
- [Claude models](https://platform.claude.com/docs/en/models/overview)

resource "anthropic_beta_skill" "code_review" {
  provider = anthropic.dev

  deletion_protection = var.deletion_protection

  file {
    path   = "code-review/SKILL.md"
    source = "${path.module}/skills/code-review/SKILL.md"
  }
}
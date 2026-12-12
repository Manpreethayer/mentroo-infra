# A GitHub deployment environment holding everything the deploy pipeline needs, so nothing is
# configured by hand. Optional required reviewers turn it into an approval gate (prod).

variable "repository" { type = string }
variable "environment" { type = string }
variable "branch_pattern" {
  description = "Only refs matching this may deploy here."
  type        = string
  default     = "main"
}
variable "reviewer_user_ids" {
  description = "GitHub user ids who must approve each deployment (empty = no approval)."
  type        = list(number)
  default     = []
}
variable "reviewer_team_ids" {
  type    = list(number)
  default = []
}
variable "secrets" {
  type      = map(string)
  sensitive = true
}
variable "secret_names" {
  description = "Keys of `secrets` (for_each keys can't be sensitive)."
  type        = list(string)
}
variable "variables" {
  type = map(string)
}
variable "variable_names" {
  description = "Keys of `variables` (for_each keys must be known at plan time)."
  type        = list(string)
}

resource "github_repository_environment" "this" {
  repository          = var.repository
  environment         = var.environment
  prevent_self_review = length(var.reviewer_user_ids) + length(var.reviewer_team_ids) > 0

  dynamic "reviewers" {
    for_each = length(var.reviewer_user_ids) + length(var.reviewer_team_ids) > 0 ? [1] : []
    content {
      users = var.reviewer_user_ids
      teams = var.reviewer_team_ids
    }
  }

  # Works whether or not the branch is protected yet.
  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "this" {
  repository     = var.repository
  environment    = github_repository_environment.this.environment
  branch_pattern = var.branch_pattern
}

resource "github_actions_environment_secret" "this" {
  for_each = toset(var.secret_names)

  repository  = var.repository
  environment = github_repository_environment.this.environment
  secret_name = each.key
  value       = var.secrets[each.key]
}

resource "github_actions_environment_variable" "this" {
  for_each = toset(var.variable_names)

  repository    = var.repository
  environment   = github_repository_environment.this.environment
  variable_name = each.key
  value         = var.variables[each.key]
}

# Resolve repository identity once per environment, using the existing GitHub provider token.
terraform {
  required_providers {
    github = { source = "integrations/github" }
  }
}

variable "owner" { type = string }
variable "repository" { type = string }
variable "use_immutable_subject" {
  description = "Include GitHub owner/repository IDs. Set false only for legacy name-only OIDC subjects."
  type        = bool
  default     = true
}

# GitHub's user endpoint also returns organization accounts and their numeric IDs.
data "github_user" "owner" {
  count    = var.use_immutable_subject ? 1 : 0
  username = var.owner
}

data "github_repository" "app" {
  count     = var.use_immutable_subject ? 1 : 0
  full_name = "${var.owner}/${var.repository}"

  lifecycle {
    postcondition {
      condition     = self.repo_id > 0
      error_message = "The app repository must exist and be accessible to the GitHub provider token."
    }
  }
}

output "repository_subject" {
  description = "Repository part of the OIDC subject; the backend adds repo: and the environment restriction."
  value = var.use_immutable_subject ? (
    "${data.github_user.owner[0].login}@${data.github_user.owner[0].id}/${data.github_repository.app[0].name}@${data.github_repository.app[0].repo_id}"
  ) : "${var.owner}/${var.repository}"
}

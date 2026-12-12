# The Next.js web app on Vercel. CI deploys it with `vercel deploy --prebuilt`.

variable "name" { type = string }
variable "team_id" { type = string }
variable "custom_domain" {
  description = "e.g. mentroo.com. Null = <name>.vercel.app."
  type        = string
  default     = null
}
variable "env" {
  description = "Public build-time variables (NEXT_PUBLIC_*). Values are not secret."
  type        = map(string)
}
variable "function_region" {
  description = "Vercel region for server-side code (rendering). Keep it next to the API and database."
  type        = string
}
variable "env_keys" {
  description = "Keys of `env`, passed separately so for_each never depends on unknown values."
  type        = list(string)
}

resource "vercel_project" "this" {
  name           = var.name
  team_id        = var.team_id
  framework      = "nextjs"
  root_directory = "apps/web"

  resource_config = {
    function_default_regions = [var.function_region]
  }
}

resource "vercel_project_domain" "this" {
  count      = var.custom_domain == null ? 0 : 1
  project_id = vercel_project.this.id
  team_id    = var.team_id
  domain     = var.custom_domain
}

resource "vercel_project_environment_variable" "this" {
  for_each = toset(var.env_keys)

  project_id = vercel_project.this.id
  team_id    = var.team_id
  key        = each.key
  value      = var.env[each.key]
  target     = ["production", "preview"]
  sensitive  = false # NEXT_PUBLIC_* values are shipped to browsers anyway
}

output "project_id" {
  value = vercel_project.this.id
}

output "url" {
  value = var.custom_domain == null ? "https://${var.name}.vercel.app" : "https://${var.custom_domain}"
}

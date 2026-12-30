# Non-secret values live in <env>.auto.tfvars; secrets are sensitive TF_VAR_* workspace variables.

variable "environment" { type = string }
# Region: Mumbai. Keep all three in the same place: the API, database and web server-side code
# talk to each other on every request.
variable "aws_region" {
  type    = string
  default = "ap-south-1"
}
variable "domain" { type = string }
variable "certificate_arn" {
  type = string
  validation {
    # A load balancer can only use a certificate from its own region.
    condition     = can(regex("^arn:aws:acm:${var.aws_region}:", var.certificate_arn))
    error_message = "certificate_arn must be an ACM certificate in aws_region (request it in that region)."
  }
}

# --- sizing and safeguards (the only intended differences between environments) ---
variable "services" {
  type = map(object({
    cpu       = number
    memory    = number
    min_count = number
    max_count = number
  }))
}
variable "redis_node_type" { type = string }
variable "redis_multi_az" { type = bool }
variable "single_nat_gateway" { type = bool }
variable "deletion_protection" { type = bool }
variable "supabase_instance_size" {
  type    = string
  default = null
}
variable "release_reviewer_user_ids" {
  type    = list(number)
  default = []
}

# --- accounts ---
variable "github_owner" { type = string }
variable "github_repository" { type = string }
variable "github_oidc_use_immutable_subject" {
  description = "Discover GitHub IDs for immutable OIDC subjects. Set false only for legacy name-only subjects."
  type        = bool
  default     = true
}
variable "create_github_oidc_provider" {
  type    = bool
  default = true
}
variable "supabase_organization_id" { type = string }
variable "supabase_region" {
  type    = string
  default = "ap-south-1"
}
variable "vercel_function_region" {
  type    = string
  default = "bom1"
}
variable "vercel_team_id" { type = string }
variable "email_from" {
  description = "Verified SendGrid sender for Supabase codes and API invitations."
  type        = string
  default     = "notifications@mentroo.com"
}
variable "email_reply_to" {
  description = "Monitored inbox for replies to board and collection invitations."
  type        = string
  default     = "support@mentroo.com"
}
variable "alarm_email" { type = string }
variable "turnstile_site_key" {
  type    = string
  default = ""
}

# --- secrets (TF_VAR_*) ---
variable "vercel_api_token" {
  type      = string
  sensitive = true
}
variable "sendgrid_api_key" {
  type      = string
  sensitive = true
}
variable "turnstile_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "cloudflare_sfu_app_id" {
  description = "Cloudflare Realtime SFU App ID (calls). Required only when audio calls are enabled."
  type        = string
  default     = ""
  sensitive   = true
}
variable "cloudflare_sfu_app_secret" {
  description = "Cloudflare Realtime SFU App Secret. Required only when audio calls are enabled."
  type        = string
  default     = ""
  sensitive   = true
}
variable "cloudflare_turn_key_id" {
  description = "Cloudflare Realtime TURN key id. Required only when audio calls are enabled."
  type        = string
  default     = ""
  sensitive   = true
}
variable "cloudflare_turn_api_token" {
  description = "API token of that TURN key. Required only when audio calls are enabled."
  type        = string
  default     = ""
  sensitive   = true
}

# --- error reports (Sentry); see docs/setup.md "Error reports" ---
variable "sentry_dsn_web" {
  type    = string
  default = ""
}
variable "sentry_org" {
  type    = string
  default = ""
}
variable "sentry_project_web" {
  type    = string
  default = ""
}
variable "sentry_dsn_server" {
  type      = string
  default   = ""
  sensitive = true
}
variable "sentry_auth_token" {
  type      = string
  default   = ""
  sensitive = true
}

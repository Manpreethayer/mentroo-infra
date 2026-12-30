variable "name" {
  description = "Resource name prefix, e.g. mentroo-prod."
  type        = string
}

# --- Network -------------------------------------------------------------------------------------
variable "vpc_cidr" {
  type    = string
  default = "10.50.0.0/16"
}

variable "az_count" {
  type    = number
  default = 3
}

variable "single_nat_gateway" {
  description = "One NAT for all AZs (cheaper) vs one per AZ (survives an AZ outage)."
  type        = bool
  default     = false
}

# --- Public endpoints ----------------------------------------------------------------------------
variable "api_domain" {
  description = "e.g. api.mentroo.com"
  type        = string
}

variable "collab_domain" {
  description = "e.g. collab.mentroo.com (board sync over WebSockets)"
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate (same region) covering api_domain and collab_domain."
  type        = string
}

variable "invite_from" {
  description = "Verified sender address for Mentroo board and collection invitations."
  type        = string
}

variable "invite_reply_to" {
  description = "Monitored inbox for replies to board and collection invitations."
  type        = string
}

variable "web_url" {
  description = "The web app's origin: CORS for the API and the storage buckets, and invite links."
  type        = string
}

# --- Services ------------------------------------------------------------------------------------
variable "services" {
  description = "Sizing per service (api, collab). CPU units / MiB as Fargate expects."
  type = map(object({
    cpu       = number
    memory    = number
    min_count = number
    max_count = number
  }))
  default = {
    api    = { cpu = 512, memory = 1024, min_count = 2, max_count = 10 }
    collab = { cpu = 512, memory = 1024, min_count = 2, max_count = 10 }
  }

  validation {
    condition     = toset(keys(var.services)) == toset(["api", "collab"])
    error_message = "services must have exactly two entries: api and collab."
  }
}

variable "bootstrap_image_tag" {
  description = "Tag used only when Terraform first creates task definitions; CI deploys real SHAs."
  type        = string
  default     = "main"
}

# --- Redis ---------------------------------------------------------------------------------------
variable "redis_node_type" {
  type    = string
  default = "cache.t4g.small"
}

variable "redis_multi_az" {
  description = "Primary + replica in another AZ with automatic failover (prod, qa)."
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Protect the load balancer and the storage buckets from accidental deletion (prod)."
  type        = bool
  default     = true
}

# --- App configuration ---------------------------------------------------------------------------
variable "supabase_url" { type = string }

variable "app_env" {
  description = "dev, qa or prod: tags error reports with their environment."
  type        = string
}

variable "app_secrets" {
  description = "Secret app settings, stored in Secrets Manager and injected into containers."
  type = object({
    database_url              = string
    invite_smtp_url           = string
    cloudflare_sfu_app_id     = string
    cloudflare_sfu_app_secret = string
    cloudflare_turn_key_id    = string
    cloudflare_turn_api_token = string
    # Error reports (Sentry) from api and collab; empty = off.
    sentry_dsn = string
  })
  sensitive = true
}

# --- Ops -----------------------------------------------------------------------------------------
variable "alarm_email" {
  description = "Where CloudWatch alarms are sent (confirm the SNS subscription email once)."
  type        = string
}

variable "log_retention_days" {
  type    = number
  default = 30
}

# --- CI deploy access (GitHub OIDC, no long-lived keys) -----------------------------------------
variable "github_repository" {
  description = "App repository identity in the OIDC subject: owner@owner_id/name@repository_id, or owner/name for legacy subjects."
  type        = string
}

variable "github_environment" {
  description = "Only workflows running in this GitHub environment may assume the deploy role."
  type        = string
  default     = "prod"
}

variable "create_github_oidc_provider" {
  description = "false if the AWS account already has the GitHub OIDC provider."
  type        = bool
  default     = true
}

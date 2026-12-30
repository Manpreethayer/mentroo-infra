# One Mentroo environment. dev, qa and prod all use this module, so they run the same
# architecture (AWS ECS + ElastiCache + S3, Supabase, Vercel, Cloudflare Realtime) and differ only
# in sizing and safeguards. What passes QA is what runs in production.

terraform {
  required_providers {
    aws      = { source = "hashicorp/aws" }
    supabase = { source = "supabase/supabase" }
    vercel   = { source = "vercel/vercel" }
    github   = { source = "integrations/github" }
    random   = { source = "hashicorp/random" }
  }
}

# --- Identity --------------------------------------------------------------------------------
variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "environment must be dev, qa or prod."
  }
}
variable "name_prefix" {
  type    = string
  default = "mentroo"
}
variable "domain" {
  description = "Web origin host, e.g. mentroo.com (prod) or dev.mentroo.com. The API and board sync use api.<domain> and collab.<domain>."
  type        = string
}
variable "certificate_arn" {
  description = "ACM certificate covering api.<domain> and collab.<domain>."
  type        = string
}

# --- Sizing and safeguards (the only intended differences between environments) ----------------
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
  description = "Supabase compute size on paid plans; null = plan default."
  type        = string
  default     = null
}
variable "release_reviewer_user_ids" {
  description = "GitHub user ids who must approve each deploy (prod). Empty = automatic."
  type        = list(number)
  default     = []
}

# --- Accounts and integrations ------------------------------------------------------------------
variable "github_owner" { type = string }
variable "github_repository" { type = string }
variable "github_oidc_use_immutable_subject" {
  description = "Discover GitHub IDs for immutable OIDC subjects. Set false only for legacy name-only subjects."
  type        = bool
  default     = true
}

module "github_identity" {
  source = "../github-identity"

  owner                 = var.github_owner
  repository            = var.github_repository
  use_immutable_subject = var.github_oidc_use_immutable_subject
}

variable "create_github_oidc_provider" {
  description = "false when another environment in the same AWS account already created it."
  type        = bool
  default     = true
}
variable "supabase_organization_id" { type = string }
variable "supabase_region" { type = string }
variable "vercel_team_id" { type = string }
variable "vercel_function_region" {
  description = "Vercel region for the web app's server-side code, e.g. bom1 (Mumbai)."
  type        = string
}
variable "vercel_api_token" {
  type      = string
  sensitive = true
}
variable "sendgrid_api_key" {
  type      = string
  sensitive = true
}
variable "email_from" {
  type = string
  validation {
    condition     = var.environment != "prod" || var.email_from == "notifications@mentroo.com"
    error_message = "Set the production email_from to notifications@mentroo.com or remove the HCP override."
  }
}
variable "email_reply_to" {
  type = string
  validation {
    condition     = var.environment != "prod" || var.email_reply_to == "support@mentroo.com"
    error_message = "Production invitation replies must go to support@mentroo.com."
  }
}
variable "email_from_name" {
  type    = string
  default = "Mentroo"
}
variable "alarm_email" { type = string }
variable "turnstile_site_key" {
  type    = string
  default = ""
  validation {
    condition = var.environment != "prod" || (
      trimspace(var.turnstile_site_key) != "" &&
      !can(regex("^[123]x0+[A-Z]{2}$", trimspace(var.turnstile_site_key)))
    )
    error_message = "Production requires a live Turnstile site key and its paired secret."
  }
}
variable "turnstile_secret" {
  type      = string
  default   = ""
  sensitive = true
  validation {
    # With only the secret, Supabase demands a check the web app can't show: nobody could sign in.
    condition     = nonsensitive((trimspace(var.turnstile_site_key) == "") == (trimspace(var.turnstile_secret) == ""))
    error_message = "Set both turnstile_site_key and turnstile_secret, or neither."
  }
  validation {
    condition     = var.environment != "prod" || !can(regex("^[123]x0+[A-Z]{2}$", trimspace(var.turnstile_secret)))
    error_message = "Production cannot use a Turnstile test secret."
  }
}
variable "cloudflare_sfu_app_id" {
  description = "Cloudflare Realtime SFU App ID (calls) for this environment."
  type        = string
  default     = ""
  sensitive   = true
}
variable "cloudflare_sfu_app_secret" {
  description = "Cloudflare Realtime SFU App Secret for this environment."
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
  description = "API token of that TURN key (shown once at creation). Server-side only."
  type        = string
  default     = ""
  sensitive   = true
}

# --- Error reports (Sentry) -----------------------------------------------------------------------
variable "sentry_dsn_web" {
  description = "DSN of the Sentry project for the web app (public: browsers send to it through our tunnel). Empty = off."
  type        = string
  default     = ""
}
variable "sentry_dsn_server" {
  description = "DSN of the Sentry project for api and collab. Empty = off."
  type        = string
  default     = ""
  sensitive   = true
}
variable "sentry_org" {
  description = "Sentry organization slug, for uploading the web app's source maps. Empty = no upload."
  type        = string
  default     = ""
}
variable "sentry_project_web" {
  description = "Sentry project slug of the web app, for source maps."
  type        = string
  default     = ""
}
variable "sentry_auth_token" {
  description = "Sentry auth token (scope: project:releases) for uploading source maps in CI. Empty = no upload."
  type        = string
  default     = ""
  sensitive   = true
}

locals {
  name          = "${var.name_prefix}-${var.environment}"
  web_url       = "https://${var.domain}"
  api_domain    = "api.${var.domain}"
  collab_domain = "collab.${var.domain}"
}

module "supabase" {
  source = "../supabase-project"

  name             = local.name
  organization_id  = var.supabase_organization_id
  region           = var.supabase_region
  instance_size    = var.supabase_instance_size
  web_url          = local.web_url
  sendgrid_api_key = var.sendgrid_api_key
  email_from       = var.email_from
  email_from_name  = var.email_from_name
  turnstile_secret = var.turnstile_secret
}

module "backend" {
  source = "../aws-backend"

  name                = local.name
  app_env             = var.environment
  api_domain          = local.api_domain
  collab_domain       = local.collab_domain
  certificate_arn     = var.certificate_arn
  web_url             = local.web_url
  invite_from         = var.email_from
  invite_reply_to     = var.email_reply_to
  supabase_url        = module.supabase.url
  alarm_email         = var.alarm_email
  services            = var.services
  redis_node_type     = var.redis_node_type
  redis_multi_az      = var.redis_multi_az
  single_nat_gateway  = var.single_nat_gateway
  deletion_protection = var.deletion_protection
  log_retention_days  = var.environment == "prod" ? 180 : 30
  github_repository   = module.github_identity.repository_subject
  github_environment  = var.environment

  create_github_oidc_provider = var.create_github_oidc_provider

  app_secrets = {
    database_url              = module.supabase.db_transaction_url
    invite_smtp_url           = trimspace(var.sendgrid_api_key) == "" ? "" : "smtp://apikey:${urlencode(var.sendgrid_api_key)}@smtp.sendgrid.net:587"
    cloudflare_sfu_app_id     = var.cloudflare_sfu_app_id
    cloudflare_sfu_app_secret = var.cloudflare_sfu_app_secret
    cloudflare_turn_key_id    = var.cloudflare_turn_key_id
    cloudflare_turn_api_token = var.cloudflare_turn_api_token
    sentry_dsn                = var.sentry_dsn_server
  }
}

module "web" {
  source = "../vercel-web"

  name            = "${local.name}-web"
  team_id         = var.vercel_team_id
  function_region = var.vercel_function_region
  custom_domain   = var.domain
  env = merge({
    NEXT_PUBLIC_APP_URL           = local.web_url
    NEXT_PUBLIC_API_URL           = module.backend.api_url
    NEXT_PUBLIC_COLLAB_URL        = module.backend.collab_ws_url
    NEXT_PUBLIC_SUPABASE_URL      = module.supabase.url
    NEXT_PUBLIC_SUPABASE_ANON_KEY = module.supabase.anon_key
    # The buckets' origins, for the security policy (images, recordings and books load from them).
    NEXT_PUBLIC_STORAGE_ORIGIN = join(" ", module.backend.storage_origins)
    NEXT_PUBLIC_APP_ENV        = var.environment
    }, var.turnstile_site_key == "" ? {} : {
    NEXT_PUBLIC_TURNSTILE_SITE_KEY = var.turnstile_site_key
    }, var.sentry_dsn_web == "" ? {} : {
    # The browser's DSN, and the same on the web server, which forwards the browser's reports.
    NEXT_PUBLIC_SENTRY_DSN = var.sentry_dsn_web
    SENTRY_DSN             = var.sentry_dsn_web
  })
  env_keys = concat(
    ["NEXT_PUBLIC_APP_URL", "NEXT_PUBLIC_API_URL", "NEXT_PUBLIC_COLLAB_URL", "NEXT_PUBLIC_SUPABASE_URL", "NEXT_PUBLIC_SUPABASE_ANON_KEY", "NEXT_PUBLIC_STORAGE_ORIGIN", "NEXT_PUBLIC_APP_ENV"],
    var.turnstile_site_key == "" ? [] : ["NEXT_PUBLIC_TURNSTILE_SITE_KEY"],
    var.sentry_dsn_web == "" ? [] : ["NEXT_PUBLIC_SENTRY_DSN", "SENTRY_DSN"],
  )
}

# The same variable names in every environment, so one deploy workflow serves all of them.
module "github" {
  source = "../github-environment"

  repository        = var.github_repository
  environment       = var.environment
  reviewer_user_ids = var.release_reviewer_user_ids
  secrets = merge({
    DATABASE_MIGRATION_URL = module.supabase.db_session_url
    VERCEL_TOKEN           = var.vercel_api_token
    }, nonsensitive(var.sentry_auth_token == "") ? {} : {
    SENTRY_AUTH_TOKEN = var.sentry_auth_token
  })
  secret_names = concat(
    ["DATABASE_MIGRATION_URL", "VERCEL_TOKEN"],
    nonsensitive(var.sentry_auth_token == "") ? [] : ["SENTRY_AUTH_TOKEN"],
  )
  variables = merge({
    AWS_REGION          = module.backend.region
    AWS_DEPLOY_ROLE_ARN = module.backend.deploy_role_arn
    ECR_REGISTRY        = module.backend.ecr_registry
    ECS_CLUSTER         = module.backend.cluster_name
    ECR_REPO_API        = module.backend.ecr_repositories["api"]
    ECR_REPO_COLLAB     = module.backend.ecr_repositories["collab"]
    TASK_FAMILY_API     = module.backend.task_families["api"]
    TASK_FAMILY_COLLAB  = module.backend.task_families["collab"]
    VERCEL_ORG_ID       = var.vercel_team_id
    VERCEL_PROJECT_ID   = module.web.project_id
    API_URL             = module.backend.api_url
    COLLAB_HTTP_URL     = module.backend.collab_http_url
    WEB_URL             = local.web_url
    # For the deploy's check that the public key reaches no table (the key is public anyway).
    SUPABASE_URL      = module.supabase.url
    SUPABASE_ANON_KEY = module.supabase.anon_key
    # GitHub rejects empty values: these are only written when source maps are set up.
    }, var.sentry_org == "" ? {} : {
    SENTRY_ORG     = var.sentry_org
    SENTRY_PROJECT = var.sentry_project_web
  })
  variable_names = concat([
    "AWS_REGION", "AWS_DEPLOY_ROLE_ARN", "ECR_REGISTRY", "ECS_CLUSTER",
    "ECR_REPO_API", "ECR_REPO_COLLAB", "TASK_FAMILY_API", "TASK_FAMILY_COLLAB",
    "VERCEL_ORG_ID", "VERCEL_PROJECT_ID", "API_URL", "COLLAB_HTTP_URL", "WEB_URL",
    "SUPABASE_URL", "SUPABASE_ANON_KEY",
  ], var.sentry_org == "" ? [] : ["SENTRY_ORG", "SENTRY_PROJECT"])
}

output "urls" {
  value = {
    web      = local.web_url
    api      = module.backend.api_url
    collab   = module.backend.collab_ws_url
    supabase = module.supabase.url
  }
}

output "dns" {
  description = "Create these DNS records (CNAME, not proxied)."
  value = {
    (local.api_domain)    = module.backend.load_balancer_dns_name
    (local.collab_domain) = module.backend.load_balancer_dns_name
    (var.domain)          = "See the Vercel project's domain settings"
  }
}

output "buckets" {
  value = module.backend.buckets
}

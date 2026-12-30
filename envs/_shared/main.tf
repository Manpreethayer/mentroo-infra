# Identical for dev, qa and prod. Differences live only in <env>.auto.tfvars.
module "environment" {
  source = "../../modules/environment"

  environment                       = var.environment
  domain                            = var.domain
  certificate_arn                   = var.certificate_arn
  services                          = var.services
  redis_node_type                   = var.redis_node_type
  redis_multi_az                    = var.redis_multi_az
  single_nat_gateway                = var.single_nat_gateway
  deletion_protection               = var.deletion_protection
  supabase_instance_size            = var.supabase_instance_size
  release_reviewer_user_ids         = var.release_reviewer_user_ids
  github_owner                      = var.github_owner
  github_repository                 = var.github_repository
  github_oidc_use_immutable_subject = var.github_oidc_use_immutable_subject
  create_github_oidc_provider       = var.create_github_oidc_provider
  supabase_organization_id          = var.supabase_organization_id
  supabase_region                   = var.supabase_region
  vercel_team_id                    = var.vercel_team_id
  vercel_function_region            = var.vercel_function_region
  vercel_api_token                  = var.vercel_api_token
  sendgrid_api_key                  = var.sendgrid_api_key
  email_from                        = var.email_from
  email_reply_to                    = var.email_reply_to
  alarm_email                       = var.alarm_email
  turnstile_site_key                = var.turnstile_site_key
  turnstile_secret                  = var.turnstile_secret
  cloudflare_sfu_app_id             = var.cloudflare_sfu_app_id
  cloudflare_sfu_app_secret         = var.cloudflare_sfu_app_secret
  cloudflare_turn_key_id            = var.cloudflare_turn_key_id
  cloudflare_turn_api_token         = var.cloudflare_turn_api_token
  sentry_dsn_web                    = var.sentry_dsn_web
  sentry_dsn_server                 = var.sentry_dsn_server
  sentry_org                        = var.sentry_org
  sentry_project_web                = var.sentry_project_web
  sentry_auth_token                 = var.sentry_auth_token
}

output "urls" {
  value = module.environment.urls
}

output "dns" {
  value = module.environment.dns
}

output "buckets" {
  value = module.environment.buckets
}

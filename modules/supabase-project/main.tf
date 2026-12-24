# One Supabase project: Postgres + Auth (email code via SendGrid, guests, optional Turnstile).

variable "name" { type = string }
variable "organization_id" { type = string }
variable "region" { type = string }
variable "web_url" {
  description = "Public web origin; the only place auth may redirect to."
  type        = string
}
variable "instance_size" {
  description = "Compute size (paid plans), e.g. \"small\". Null = plan default."
  type        = string
  default     = null
}
variable "sendgrid_api_key" {
  type      = string
  sensitive = true
}
variable "email_from" { type = string }
variable "email_from_name" { type = string }
variable "turnstile_secret" {
  type      = string
  default   = ""
  sensitive = true
}
variable "guest_sign_ins_per_hour" {
  description = "Anonymous sign-ins (guests joining a board) per hour per IP. A school or office shares one address, so keep it generous."
  type        = number
  default     = 300
}

resource "random_password" "db" {
  length  = 32
  special = false
}

resource "supabase_project" "this" {
  organization_id   = var.organization_id
  name              = var.name
  database_password = random_password.db.result
  region            = var.region
  instance_size     = var.instance_size

  lifecycle {
    # Never delete a database by accident: any plan that would destroy or replace the project
    # (e.g. a region change) fails instead. To delete one on purpose, set this to false in a
    # short-lived PR, destroy, then set it back. Terraform doesn't allow a variable here.
    ignore_changes  = [database_password]
    prevent_destroy = true
  }
}

data "supabase_pooler" "this" {
  project_ref = supabase_project.this.id
}

data "supabase_apikeys" "this" {
  project_ref = supabase_project.this.id
}

resource "supabase_settings" "this" {
  project_ref = supabase_project.this.id

  # The provider waits for project services (including Realtime) before updating auth.
  # Allow temporary service recovery without bypassing the readiness check.
  timeouts {
    create = "15m"
    update = "15m"
  }

  # Supabase Management API auth config. Email code (6 digits, 10 min), with every auth email
  # sent through SendGrid SMTP (Supabase's own mailer is rate limited). Same as local
  # development (supabase/config.toml in the app repo).
  auth = jsonencode({
    site_url               = var.web_url
    uri_allow_list         = "${var.web_url}/**"
    external_email_enabled = true
    # Off, or a guest could attach any email to their account without a code.
    mailer_autoconfirm = false
    mailer_otp_length  = 6
    mailer_otp_exp     = 600
    smtp_host          = "smtp.sendgrid.net"
    smtp_port          = "587"
    smtp_user          = "apikey"
    smtp_pass          = var.sendgrid_api_key
    smtp_admin_email   = var.email_from
    smtp_sender_name   = var.email_from_name
    smtp_max_frequency = 60

    # Bot protection on "send me a code" and on guest sign-ins (Cloudflare Turnstile), when set.
    security_captcha_enabled  = var.turnstile_secret != ""
    security_captcha_provider = "turnstile"
    security_captcha_secret   = var.turnstile_secret

    # A 6-digit code instead of a magic link (the app repo's supabase/templates/otp.html).
    mailer_subjects_magic_link            = "Your Mentroo sign-in code"
    mailer_templates_magic_link_content   = file("${path.module}/templates/otp.html")
    mailer_subjects_confirmation          = "Your Mentroo sign-in code"
    mailer_templates_confirmation_content = file("${path.module}/templates/otp.html")

    # Guests: people join a board from a link with just a name (anonymous sign-ins). A guest who
    # signs up confirms their email with the same code and keeps their boards.
    external_anonymous_users_enabled      = true
    rate_limit_anonymous_users            = var.guest_sign_ins_per_hour
    mailer_subjects_email_change          = "Verify your email for Mentroo"
    mailer_templates_email_change_content = file("${path.module}/templates/otp.html")
  })
}

output "project_ref" {
  value = supabase_project.this.id
}

output "url" {
  value = "https://${supabase_project.this.id}.supabase.co"
}

output "anon_key" {
  value = data.supabase_apikeys.this.anon_key
}

# Supavisor: session mode (5432) for migrations, transaction mode (6543) for app traffic.
output "db_session_url" {
  # The API may return only transaction mode; the shared pooler's session endpoint uses port 5432.
  value = replace(
    try(
      data.supabase_pooler.this.url["session"],
      replace(data.supabase_pooler.this.url["transaction"], ":6543/", ":5432/")
    ),
    "[YOUR-PASSWORD]",
    random_password.db.result
  )
  sensitive = true
}

output "db_transaction_url" {
  value     = replace(data.supabase_pooler.this.url["transaction"], "[YOUR-PASSWORD]", random_password.db.result)
  sensitive = true
}

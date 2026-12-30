# Plans a whole environment against mock providers: no accounts or credentials needed. Catches
# wiring mistakes (unknown for_each keys, missing settings) before a real plan in HCP Terraform.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["ap-south-1a", "ap-south-1b", "ap-south-1c"] }
  }
  mock_data "aws_region" {
    defaults = { region = "ap-south-1", name = "ap-south-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}
mock_provider "supabase" {
  mock_data "supabase_pooler" {
    defaults = { url = { transaction = "postgresql://postgres.ref:[YOUR-PASSWORD]@pooler:6543/postgres" } }
  }
}
mock_provider "vercel" {}
mock_provider "random" {}
mock_provider "github" {
  mock_data "github_user" {
    defaults = { id = "1", login = "owner" }
  }
  mock_data "github_repository" {
    defaults = { name = "mentroo", repo_id = 2 }
  }
}

variables {
  environment              = "dev"
  domain                   = "dev.mentroo.com"
  certificate_arn          = "arn:aws:acm:ap-south-1:123456789012:certificate/abc"
  github_owner             = "owner"
  github_repository        = "mentroo"
  supabase_organization_id = "org"
  supabase_region          = "ap-south-1"
  vercel_team_id           = "team_x"
  vercel_function_region   = "bom1"
  vercel_api_token         = "token"
  sendgrid_api_key         = "key"
  email_from               = "notifications@mentroo.com"
  email_reply_to           = "support@mentroo.com"
  alarm_email              = "ops@example.com"
  services = {
    api    = { cpu = 256, memory = 512, min_count = 1, max_count = 2 }
    collab = { cpu = 256, memory = 512, min_count = 1, max_count = 2 }
  }
  redis_node_type     = "cache.t4g.micro"
  redis_multi_az      = false
  single_nat_gateway  = true
  deletion_protection = false
  # V1 must plan without optional media credentials.
}

run "plans" {
  command = plan
  assert {
    condition     = output.urls.api == "https://api.dev.mentroo.com" && output.urls.collab == "wss://collab.dev.mentroo.com"
    error_message = "The API and board sync live on api.<domain> and collab.<domain>."
  }
}

run "turnstile_needs_both_keys" {
  command = plan
  variables {
    turnstile_secret = "secret"
  }
  expect_failures = [var.turnstile_secret]
}

run "turnstile_needs_server_key" {
  command = plan
  variables {
    turnstile_site_key = "site"
  }
  expect_failures = [var.turnstile_secret]
}

run "production_requires_captcha" {
  command = plan
  variables {
    environment = "prod"
  }
  expect_failures = [var.turnstile_site_key]
}

run "production_rejects_test_captcha" {
  command = plan
  variables {
    environment        = "prod"
    turnstile_site_key = "1x00000000000000000000AA"
    turnstile_secret   = "test"
  }
  expect_failures = [var.turnstile_site_key]
}

run "production_rejects_test_secret" {
  command = plan
  variables {
    environment        = "prod"
    turnstile_site_key = "mock-site"
    turnstile_secret   = "1x0000000000000000000000000000000AA"
  }
  expect_failures = [var.turnstile_secret]
}

run "production_rejects_old_support_sender" {
  command = plan
  variables {
    environment        = "prod"
    email_from         = "support@mentroo.com"
    turnstile_site_key = "mock-site"
    turnstile_secret   = "mock-secret"
  }
  expect_failures = [var.email_from]
}

run "production_rejects_unmonitored_replies" {
  command = plan
  variables {
    environment        = "prod"
    email_reply_to     = "notifications@mentroo.com"
    turnstile_site_key = "mock-site"
    turnstile_secret   = "mock-secret"
  }
  expect_failures = [var.email_reply_to]
}

run "production_retains_security_logs" {
  command = plan
  variables {
    environment        = "prod"
    turnstile_site_key = "mock-site"
    turnstile_secret   = "mock-secret"
  }
  assert {
    condition     = module.backend.log_retention_days == 180
    error_message = "Production must retain API and collaboration logs for 180 days."
  }
}

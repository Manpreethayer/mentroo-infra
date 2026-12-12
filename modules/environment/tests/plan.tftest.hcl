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
  email_from               = "support@mentroo.com"
  alarm_email              = "ops@example.com"
  services = {
    api    = { cpu = 256, memory = 512, min_count = 1, max_count = 2 }
    collab = { cpu = 256, memory = 512, min_count = 1, max_count = 2 }
  }
  redis_node_type           = "cache.t4g.micro"
  redis_multi_az            = false
  single_nat_gateway        = true
  deletion_protection       = false
  cloudflare_sfu_app_id     = "sfu-app-id-123"
  cloudflare_sfu_app_secret = "sfu-app-secret-0123456789"
  cloudflare_turn_key_id    = "turn-key"
  cloudflare_turn_api_token = "turn-token"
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
  expect_failures = [check.turnstile_pair]
}

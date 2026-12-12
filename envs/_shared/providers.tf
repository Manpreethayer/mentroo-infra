# Credentials come from each HCP Terraform workspace (never committed):
#   AWS: dynamic provider credentials (OIDC, recommended) or access keys
#   SUPABASE_ACCESS_TOKEN, VERCEL_API_TOKEN, GITHUB_TOKEN, GITHUB_OWNER
provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      project     = "mentroo"
      environment = var.environment
      managed_by  = "terraform"
    }
  }
}
provider "supabase" {}
provider "vercel" {
  team = var.vercel_team_id
}
provider "github" {}
provider "random" {}

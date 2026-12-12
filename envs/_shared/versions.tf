terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.71"
    }
    supabase = {
      source  = "supabase/supabase"
      version = "~> 1.11"
    }
    vercel = {
      source  = "vercel/vercel"
      version = "~> 5.24"
    }
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

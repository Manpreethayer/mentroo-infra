# State + secrets in HCP Terraform (organization from TF_CLOUD_ORGANIZATION).
terraform {
  cloud {
    workspaces {
      name = "mentroo-prod"
    }
  }
}

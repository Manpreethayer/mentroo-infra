output "api_url" {
  value = "https://${var.api_domain}"
}

output "collab_http_url" {
  value = "https://${var.collab_domain}"
}

output "collab_ws_url" {
  value = "wss://${var.collab_domain}"
}

output "load_balancer_dns_name" {
  description = "Point api_domain and collab_domain here (CNAME, DNS-only / not proxied)."
  value       = aws_lb.this.dns_name
}

output "cluster_name" {
  value = aws_ecs_cluster.this.name
}

output "service_names" {
  value = { for k, s in aws_ecs_service.this : k => s.name }
}

output "task_families" {
  value = { for k, t in aws_ecs_task_definition.this : k => t.family }
}

output "ecr_registry" {
  value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${local.region}.amazonaws.com"
}

output "ecr_repositories" {
  value = { for k, r in aws_ecr_repository.this : k => r.name }
}

output "buckets" {
  value = { for k, b in aws_s3_bucket.this : k => b.bucket }
}

output "storage_origins" {
  description = "Where signed file URLs point (the web app's security policy allows these)."
  value       = [for b in aws_s3_bucket.this : "https://${b.bucket_regional_domain_name}"]
}

output "deploy_role_arn" {
  value = aws_iam_role.deploy.arn
}

output "region" {
  value = local.region
}

output "log_retention_days" {
  value = aws_cloudwatch_log_group.this["api"].retention_in_days
}

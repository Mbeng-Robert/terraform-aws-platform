output "vpc_id" {
  description = "Dev VPC ID."
  value       = module.vpc.vpc_id
}

output "eks_cluster_name" {
  description = "Dev EKS cluster name. Get a kubeconfig with: aws eks update-kubeconfig --name <this value>"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Dev EKS API endpoint."
  value       = module.eks.cluster_endpoint
}

output "eks_oidc_provider_arn" {
  description = "Dev cluster OIDC provider ARN for building IRSA roles."
  value       = module.eks.oidc_provider_arn
}

output "rds_endpoint" {
  description = "Dev RDS PostgreSQL endpoint (host:port). Reachable only from inside the VPC."
  value       = module.rds.endpoint
}

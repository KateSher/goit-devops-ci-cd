output "s3_bucket_name" {
  description = "Назва S3-бакета для стану Terraform"
  value       = module.s3_backend.bucket_name
}

output "s3_bucket_url" {
  description = "URL S3-бакета"
  value       = module.s3_backend.bucket_url
}

output "dynamodb_table_name" {
  description = "Назва таблиці блокування стану"
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  description = "Ідентифікатор VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Ідентифікатори публічних підмереж"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Ідентифікатори приватних підмереж"
  value       = module.vpc.private_subnet_ids
}

output "internet_gateway_id" {
  description = "Ідентифікатор Internet Gateway"
  value       = module.vpc.internet_gateway_id
}

output "nat_gateway_id" {
  description = "Ідентифікатор NAT Gateway"
  value       = module.vpc.nat_gateway_id
}

output "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  value       = module.ecr.repository_url
}

output "eks_cluster_name" {
  value = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "eks_node_group_name" {
  value = module.eks.node_group_name
}

output "s3_bucket_name" {
  description = "Назва S3-бакета для стану Terraform"
  value       = module.s3_backend.bucket_name
}

output "dynamodb_table_name" {
  description = "Назва таблиці блокування стану"
  value       = module.s3_backend.dynamodb_table_name
}

output "vpc_id" {
  description = "Ідентифікатор VPC"
  value       = module.vpc.vpc_id
}

output "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  value       = module.ecr.repository_url
}

output "eks_cluster_name" {
  description = "Назва EKS-кластера"
  value       = module.eks.cluster_name
}

output "jenkins_url" {
  description = "Адреса вебінтерфейсу Jenkins"
  value       = module.jenkins.url
}

output "jenkins_admin_password" {
  description = "Команда, що виводить пароль користувача admin у Jenkins"
  value       = module.jenkins.admin_password
}

output "argo_cd_url" {
  description = "Адреса вебінтерфейсу Argo CD"
  value       = module.argo_cd.url
}

output "argo_cd_admin_password" {
  description = "Команда, що виводить початковий пароль користувача admin в Argo CD"
  value       = module.argo_cd.admin_password
}

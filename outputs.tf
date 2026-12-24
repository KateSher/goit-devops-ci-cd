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

output "db_endpoint" {
  description = "Адреса бази даних для читання та запису"
  value       = module.rds.endpoint
}

output "db_reader_endpoint" {
  description = "Адреса для читання в кластері Aurora"
  value       = module.rds.reader_endpoint
}

output "db_port" {
  description = "Порт бази даних"
  value       = module.rds.port
}

output "db_engine" {
  description = "Рушій бази даних"
  value       = module.rds.engine
}

output "db_engine_version" {
  description = "Повна версія рушія, яку встановила AWS"
  value       = module.rds.engine_version
}

output "db_parameter_group" {
  description = "Назва Parameter Group бази даних"
  value       = module.rds.parameter_group_name
}

output "db_credentials" {
  description = "Команда, що виводить логін і пароль бази даних"
  value       = "aws secretsmanager get-secret-value --region ${var.aws_region} --secret-id '${module.rds.master_user_secret_arn}' --query SecretString --output text"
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

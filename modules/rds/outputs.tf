output "endpoint" {
  description = "Адреса для читання та запису"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].endpoint) : one(aws_db_instance.this[*].address)
}

output "reader_endpoint" {
  description = "Адреса для читання в кластері Aurora. Для звичайної RDS значення порожнє"
  value       = one(aws_rds_cluster.this[*].reader_endpoint)
}

output "port" {
  description = "Порт бази даних"
  value       = local.port
}

output "db_name" {
  description = "Назва початкової бази даних"
  value       = var.db_name
}

output "username" {
  description = "Ім'я головного користувача"
  value       = var.username
}

output "master_user_secret_arn" {
  description = "ARN секрету з паролем у Secrets Manager. Порожнє, якщо пароль передано у змінній password"
  value = one(flatten([
    aws_db_instance.this[*].master_user_secret[*].secret_arn,
    aws_rds_cluster.this[*].master_user_secret[*].secret_arn,
  ]))
}

output "engine" {
  description = "Рушій бази даних"
  value       = local.engine
}

output "engine_version" {
  description = "Повна версія рушія, яку встановила AWS"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].engine_version_actual) : one(aws_db_instance.this[*].engine_version_actual)
}

output "security_group_id" {
  description = "Ідентифікатор Security Group бази даних"
  value       = aws_security_group.this.id
}

output "subnet_group_name" {
  description = "Назва DB Subnet Group"
  value       = aws_db_subnet_group.this.name
}

output "parameter_group_name" {
  description = "Назва Parameter Group"
  value       = var.use_aurora ? one(aws_rds_cluster_parameter_group.this[*].name) : one(aws_db_parameter_group.this[*].name)
}

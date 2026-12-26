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

output "eks_cluster_name" {
  description = "Назва EKS-кластера"
  value       = module.eks.cluster_name
}

output "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  value       = module.ecr.repository_url
}

output "db_endpoint" {
  description = "Адреса бази даних"
  value       = module.rds.endpoint
}

output "db_engine_version" {
  description = "Повна версія PostgreSQL, яку встановила AWS"
  value       = module.rds.engine_version
}

output "app_url" {
  description = "Команда, що виводить адресу застосунку"
  value       = "kubectl get svc django-app -n django -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}'"
}

output "jenkins" {
  description = "Доступ до Jenkins: тунель, адреса та команда для пароля користувача admin"
  value = {
    port_forward   = module.jenkins.port_forward
    url            = module.jenkins.url
    admin_password = module.jenkins.admin_password
  }
}

output "argo_cd" {
  description = "Доступ до Argo CD: тунель, адреса та команда для пароля користувача admin"
  value = {
    port_forward   = module.argo_cd.port_forward
    url            = module.argo_cd.url
    admin_password = module.argo_cd.admin_password
  }
}

output "grafana" {
  description = "Доступ до Grafana: тунель, адреса та команда для пароля користувача admin"
  value = {
    port_forward   = module.monitoring.grafana_port_forward
    url            = module.monitoring.grafana_url
    admin_password = module.monitoring.grafana_admin_password
  }
}

output "prometheus" {
  description = "Доступ до Prometheus: тунель та адреса"
  value = {
    port_forward = module.monitoring.prometheus_port_forward
    url          = module.monitoring.prometheus_url
  }
}

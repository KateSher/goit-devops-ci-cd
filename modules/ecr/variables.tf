variable "ecr_name" {
  description = "Назва ECR-репозиторію"
  type        = string
}

variable "scan_on_push" {
  description = "Сканувати образи під час завантаження"
  type        = bool
}

variable "account_principal" {
  description = "ARN AWS-акаунта, якому дозволено push і pull"
  type        = string
}

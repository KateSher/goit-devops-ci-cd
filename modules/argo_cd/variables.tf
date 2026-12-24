variable "name" {
  description = "Назва Helm-релізу"
  type        = string
  default     = "argo-cd"
}

variable "namespace" {
  description = "Namespace для Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Версія Helm-чарта Argo CD"
  type        = string
}

variable "admin_cidr" {
  description = "IP-адреса, з якої дозволено доступ до Argo CD"
  type        = string
}

variable "gitops_repo_url" {
  description = "Репозиторій із Helm-чартом, за яким стежить Argo CD"
  type        = string
}

variable "image_repository" {
  description = "URL ECR-репозиторію з образом Django"
  type        = string
}

variable "app_namespace" {
  description = "Namespace для Django та PostgreSQL"
  type        = string
  default     = "django"
}

variable "app_secret_name" {
  description = "Secret із ключами DJANGO_SECRET_KEY та POSTGRES_PASSWORD"
  type        = string
  default     = "django-app-secret"
}

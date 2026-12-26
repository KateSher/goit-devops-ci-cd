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

variable "gitops_repo_url" {
  description = "Репозиторій із Helm-чартом, за яким стежить Argo CD"
  type        = string
}

variable "gitops_branch" {
  description = "Гілка GitOps-репозиторію, за якою стежить Argo CD"
  type        = string
}

variable "image_repository" {
  description = "URL ECR-репозиторію з образом Django"
  type        = string
}

variable "app_namespace" {
  description = "Namespace для Django"
  type        = string
  default     = "django"
}

variable "app_secret_name" {
  description = "Secret із ключами DJANGO_SECRET_KEY та POSTGRES_PASSWORD"
  type        = string
  default     = "django-app-secret"
}

variable "app_config" {
  description = "Змінні середовища Django: адреса бази даних, назва бази, користувач, дозволені хости"
  type        = map(string)
}

variable "db_password" {
  description = "Пароль бази даних. Не зберігається в плані та стані Terraform"
  type        = string
  sensitive   = true
  ephemeral   = true
}

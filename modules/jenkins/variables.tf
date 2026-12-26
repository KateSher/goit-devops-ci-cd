variable "name" {
  description = "Назва Helm-релізу"
  type        = string
  default     = "jenkins"
}

variable "namespace" {
  description = "Namespace для Jenkins і агентів"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Версія Helm-чарта Jenkins"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN OIDC-провайдера кластера"
  type        = string
}

variable "oidc_issuer" {
  description = "Адреса OIDC-провайдера без https://"
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN ECR-репозиторію, у який агенти завантажують образи"
  type        = string
}

variable "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  type        = string
}

variable "app_repo_url" {
  description = "Репозиторій із кодом застосунку та Jenkinsfile"
  type        = string
}

variable "app_repo_branch" {
  description = "Гілка, зміни в якій запускають pipeline"
  type        = string
}

variable "gitops_repo_url" {
  description = "Репозиторій, у якому pipeline оновлює тег образу"
  type        = string
}

variable "gitops_branch" {
  description = "Гілка GitOps-репозиторію, у яку pipeline записує тег"
  type        = string
}

variable "github_username" {
  description = "Користувач GitHub для запису в GitOps-репозиторій"
  type        = string
}

variable "github_token" {
  description = "Токен GitHub. Не зберігається в плані та стані Terraform"
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "github_token_revision" {
  description = "Збільште число, щоб записати в кластер новий токен"
  type        = number
  default     = 1
}

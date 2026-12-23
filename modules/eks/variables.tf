variable "cluster_name" {
  description = "Назва EKS-кластера"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes"
  type        = string
}

variable "private_subnet_ids" {
  description = "Приватні підмережі для кластера і робочого вузла"
  type        = list(string)
}

variable "admin_cidr" {
  description = "Дозволена зовнішня IP-адреса для доступу до Kubernetes API"
  type        = string
}

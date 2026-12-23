variable "cluster_name" {
  description = "Назва EKS-кластера"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes"
  type        = string
}

variable "private_subnet_ids" {
  description = "Приватні підмережі для кластера і робочих вузлів"
  type        = list(string)
}

variable "admin_cidr" {
  description = "Дозволена зовнішня IP-адреса для доступу до Kubernetes API"
  type        = string
}

variable "instance_type" {
  description = "Тип EC2 для робочих вузлів"
  type        = string
}

variable "node_count" {
  description = "Кількість робочих вузлів"
  type        = number
}

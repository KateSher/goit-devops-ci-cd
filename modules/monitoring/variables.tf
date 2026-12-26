variable "namespace" {
  description = "Namespace для Prometheus і Grafana"
  type        = string
  default     = "monitoring"
}

variable "prometheus_chart_version" {
  description = "Версія Helm-чарта Prometheus"
  type        = string
}

variable "grafana_chart_version" {
  description = "Версія Helm-чарта Grafana"
  type        = string
}

variable "app_namespace" {
  description = "Namespace застосунку, метрики якого показує дашборд"
  type        = string
  default     = "django"
}

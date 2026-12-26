resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
  }
}

# Разом із сервером чарт встановлює Node Exporter (метрики вузлів) і kube-state-metrics (стан об'єктів Kubernetes).
resource "helm_release" "prometheus" {
  name       = "prometheus"
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus"
  version    = var.prometheus_chart_version
  timeout    = 600

  values = [file("${path.module}/prometheus-values.yaml")]
}

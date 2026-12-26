# Пароль адміністратора чарт генерує сам і зберігає в Secret, тому його немає ні в коді, ні в стані Terraform.
resource "helm_release" "grafana" {
  name       = "grafana"
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://grafana-community.github.io/helm-charts"
  chart      = "grafana"
  version    = var.grafana_chart_version
  timeout    = 600

  values = [
    templatefile("${path.module}/grafana-values.yaml", { namespace = var.namespace }),
    yamlencode({
      dashboards = {
        default = {
          final-project = {
            json = templatefile("${path.module}/dashboards/final-project.json", {
              app_namespace = var.app_namespace
            })
          }
        }
      }
    })
  ]

  depends_on = [helm_release.prometheus]
}

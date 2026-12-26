resource "helm_release" "argo_cd" {
  name             = var.name
  namespace        = var.namespace
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  create_namespace = true
  timeout          = 600

  values = [file("${path.module}/values.yaml")]
}

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.app_namespace
  }
}

ephemeral "random_password" "django" {
  length  = 50
  special = false
}

# Атрибут data_wo передає паролі в кластер, але не записує їх у стан Terraform.
resource "kubernetes_secret_v1" "app" {
  metadata {
    name      = var.app_secret_name
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }

  data_wo = {
    DJANGO_SECRET_KEY = ephemeral.random_password.django.result
    POSTGRES_PASSWORD = var.db_password
  }
  data_wo_revision = 1
}

# Локальний чарт створює Application і реєструє GitOps-репозиторій.
resource "helm_release" "argo_apps" {
  name      = "${var.name}-apps"
  namespace = var.namespace
  chart     = "${path.module}/charts"

  values = [yamlencode({
    gitopsRepoURL = var.gitops_repo_url
    gitopsBranch  = var.gitops_branch
    appNamespace  = var.app_namespace
    # Значення, які залежать від інфраструктури, тому їх немає в Git.
    appValues = {
      image          = { repository = var.image_repository }
      config         = var.app_config
      existingSecret = var.app_secret_name
    }
  })]

  depends_on = [
    helm_release.argo_cd,
    kubernetes_secret_v1.app
  ]
}

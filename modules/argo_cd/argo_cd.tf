resource "helm_release" "argo_cd" {
  name             = var.name
  namespace        = var.namespace
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  create_namespace = true
  timeout          = 600

  values = [
    templatefile("${path.module}/values.yaml", {
      admin_cidr = var.admin_cidr
    })
  ]
}

data "kubernetes_service_v1" "argo_cd" {
  metadata {
    name      = "argocd-server"
    namespace = var.namespace
  }

  depends_on = [helm_release.argo_cd]
}

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.app_namespace
  }
}

ephemeral "random_password" "app" {
  for_each = toset(["DJANGO_SECRET_KEY", "POSTGRES_PASSWORD"])

  length  = 48
  special = false
}

# Паролі генеруються під час apply і зберігаються лише в кластері: ні в Git, ні в стані Terraform їх немає.
resource "kubernetes_secret_v1" "app" {
  metadata {
    name      = var.app_secret_name
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }

  data_wo = {
    DJANGO_SECRET_KEY = ephemeral.random_password.app["DJANGO_SECRET_KEY"].result
    POSTGRES_PASSWORD = ephemeral.random_password.app["POSTGRES_PASSWORD"].result
  }
  data_wo_revision = 1
}

# Локальний чарт створює Application і реєструє GitOps-репозиторій.
resource "helm_release" "argo_apps" {
  name      = "${var.name}-apps"
  namespace = var.namespace
  chart     = "${path.module}/charts"

  set = [
    {
      name  = "gitopsRepoURL"
      value = var.gitops_repo_url
    },
    {
      name  = "imageRepository"
      value = var.image_repository
    },
    {
      name  = "appNamespace"
      value = var.app_namespace
    }
  ]

  depends_on = [
    helm_release.argo_cd,
    kubernetes_secret_v1.app
  ]
}

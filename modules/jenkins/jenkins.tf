locals {
  agent_service_account = "jenkins-sa"
  github_secret         = "jenkins-github"
}

# IAM-роль отримують лише поди-агенти. Вона дозволяє завантажувати образи тільки в один ECR-репозиторій.
resource "aws_iam_role" "agent" {
  name = "${var.name}-agent-ecr-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${var.oidc_issuer}:aud" = "sts.amazonaws.com"
          "${var.oidc_issuer}:sub" = "system:serviceaccount:${var.namespace}:${local.agent_service_account}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "agent_ecr" {
  name = "ecr-push"
  role = aws_iam_role.agent.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart"
        ]
        Resource = var.ecr_repository_arn
      }
    ]
  })
}

resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
  }
}

# Атрибут data_wo передає токен у кластер, але не записує його в стан Terraform.
resource "kubernetes_secret_v1" "github" {
  metadata {
    name      = local.github_secret
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }

  data_wo = {
    username = var.github_username
    token    = var.github_token
  }
  data_wo_revision = var.github_token_revision
}

resource "helm_release" "jenkins" {
  name       = var.name
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  timeout    = 900

  values = [
    templatefile("${path.module}/values.yaml", {
      admin_cidr            = var.admin_cidr
      agent_service_account = local.agent_service_account
      agent_role_arn        = aws_iam_role.agent.arn
      ecr_repository_url    = var.ecr_repository_url
      app_repo_url          = var.app_repo_url
      app_repo_branch       = var.app_repo_branch
      gitops_repo_url       = var.gitops_repo_url
      github_secret         = local.github_secret
    })
  ]

  depends_on = [
    kubernetes_secret_v1.github,
    aws_iam_role_policy.agent_ecr
  ]
}

data "kubernetes_service_v1" "jenkins" {
  metadata {
    name      = var.name
    namespace = var.namespace
  }

  depends_on = [helm_release.jenkins]
}

terraform {
  required_version = ">= 1.11.0, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.1"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

variable "aws_region" {
  description = "AWS-регіон для розгортання"
  type        = string
  default     = "eu-north-1"
}

variable "eks_admin_cidr" {
  description = "Публічна IPv4-адреса адміністратора у форматі CIDR. Лише з неї доступні API кластера, Jenkins та Argo CD"
  type        = string

  validation {
    condition     = can(cidrnetmask(var.eks_admin_cidr)) && endswith(var.eks_admin_cidr, "/32")
    error_message = "Вкажіть одну публічну IPv4-адресу з префіксом /32."
  }
}

variable "eks_version" {
  description = "Версія Kubernetes зі стандартною підтримкою EKS"
  type        = string
  default     = "1.36"
}

variable "app_repo_url" {
  description = "Репозиторій із кодом застосунку та Jenkinsfile"
  type        = string
  default     = "https://github.com/KateSher/goit-devops-ci-cd.git"
}

variable "app_repo_branch" {
  description = "Гілка, зміни в якій запускають pipeline"
  type        = string
  default     = "lesson-db-module"
}

variable "gitops_repo_url" {
  description = "Репозиторій із Helm-чартом, за яким стежить Argo CD"
  type        = string
  default     = "https://github.com/KateSher/goit-devops-gitops.git"
}

variable "github_username" {
  description = "Користувач GitHub, від імені якого Jenkins оновлює тег образу"
  type        = string
  default     = "KateSher"
}

variable "github_token" {
  description = "Токен GitHub із правом запису лише в GitOps-репозиторій"
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "db_use_aurora" {
  description = "true створює кластер Aurora, false створює звичайну RDS"
  type        = bool
  default     = false
}

variable "db_engine" {
  description = "Рушій бази даних: postgres або mysql"
  type        = string
  default     = "postgres"
}

variable "db_engine_version" {
  description = "Версія рушія. null означає версію за замовчуванням із модуля"
  type        = string
  default     = null
}

variable "db_instance_class" {
  description = "Клас інстансу бази. null означає клас за замовчуванням із модуля"
  type        = string
  default     = null
}

variable "db_multi_az" {
  description = "Відмовостійке розгортання бази у двох зонах доступності"
  type        = bool
  default     = false
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project = "lesson-db-module"
    }
  }
}

locals {
  private_subnets = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]

  # Короткочасний токен доступу до кластера отримується через AWS CLI.
  eks_auth = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name, "--region", var.aws_region]
  }
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)

  exec {
    api_version = local.eks_auth.api_version
    command     = local.eks_auth.command
    args        = local.eks_auth.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)
    exec                   = local.eks_auth
  }
}

data "aws_caller_identity" "current" {}

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "katesher-lesson-db-module-tfstate-${data.aws_caller_identity.current.account_id}"
  table_name  = "lesson-db-module-terraform-locks"
}

module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = local.private_subnets
  availability_zones = [for suffix in ["a", "b", "c"] : "${var.aws_region}${suffix}"]
  vpc_name           = "lesson-db-module-vpc"
}

module "ecr" {
  source            = "./modules/ecr"
  ecr_name          = "lesson-db-module-ecr"
  scan_on_push      = true
  account_principal = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

module "rds" {
  source = "./modules/rds"

  name           = "django-db"
  use_aurora     = var.db_use_aurora
  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class
  multi_az       = var.db_multi_az
  db_name        = "django"

  # База доступна лише з приватних підмереж, у яких працюють вузли EKS.
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = local.private_subnets

  # Налаштування навчального середовища: базу можна швидко видалити без знімка.
  backup_retention_period = 1
  deletion_protection     = false
  skip_final_snapshot     = true
  apply_immediately       = true
}

module "eks" {
  source             = "./modules/eks"
  cluster_name       = "lesson-db-module-eks"
  kubernetes_version = var.eks_version
  private_subnet_ids = module.vpc.private_subnet_ids
  admin_cidr         = var.eks_admin_cidr
  instance_type      = "m7i-flex.large"
  node_count         = 2

  # Вузли повинні мати готові маршрути до NAT Gateway.
  depends_on = [module.vpc]
}

module "jenkins" {
  source             = "./modules/jenkins"
  chart_version      = "5.15.21"
  admin_cidr         = var.eks_admin_cidr
  oidc_provider_arn  = module.eks.oidc_provider_arn
  oidc_issuer        = module.eks.oidc_issuer
  ecr_repository_arn = module.ecr.repository_arn
  ecr_repository_url = module.ecr.repository_url
  app_repo_url       = var.app_repo_url
  app_repo_branch    = var.app_repo_branch
  gitops_repo_url    = var.gitops_repo_url
  github_username    = var.github_username
  github_token       = var.github_token

  # Jenkins потребує готових вузлів і StorageClass для постійного диска.
  depends_on = [module.eks]
}

module "argo_cd" {
  source           = "./modules/argo_cd"
  chart_version    = "10.20.13"
  admin_cidr       = var.eks_admin_cidr
  gitops_repo_url  = var.gitops_repo_url
  image_repository = module.ecr.repository_url

  depends_on = [module.eks]
}

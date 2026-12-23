terraform {
  required_version = ">= 1.10.0, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "aws_region" {
  description = "AWS-регіон для розгортання"
  type        = string
  default     = "eu-north-1"
}

variable "eks_admin_cidr" {
  description = "Публічна IPv4-адреса адміністратора кластера у форматі CIDR"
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

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project = "lesson-7"
    }
  }
}

data "aws_caller_identity" "current" {}

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "katesher-lesson-7-tfstate-${data.aws_caller_identity.current.account_id}"
  table_name  = "lesson-7-terraform-locks"
}

# Мережа для кластера EKS.
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = [for suffix in ["a", "b", "c"] : "${var.aws_region}${suffix}"]
  vpc_name           = "lesson-7-vpc"
}

module "ecr" {
  source            = "./modules/ecr"
  ecr_name          = "lesson-7-ecr"
  scan_on_push      = true
  account_principal = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

module "eks" {
  source             = "./modules/eks"
  cluster_name       = "lesson-7-eks"
  kubernetes_version = var.eks_version
  private_subnet_ids = module.vpc.private_subnet_ids
  admin_cidr         = var.eks_admin_cidr

  # Вузли повинні мати готові маршрути до NAT Gateway.
  depends_on = [module.vpc]
}

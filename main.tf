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
  description = "AWS-регіон для розгортання інфраструктури"
  type        = string
  default     = "us-west-2"
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project = "lesson-5"
    }
  }
}

data "aws_caller_identity" "current" {}

# S3 та DynamoDB для зберігання і блокування стану
module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "katesher-lesson-5-tfstate-${data.aws_caller_identity.current.account_id}"
  table_name  = "terraform-locks"
}

# Мережева інфраструктура
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = [for suffix in ["a", "b", "c"] : "${var.aws_region}${suffix}"]
  vpc_name           = "lesson-5-vpc"
}

# Приватний реєстр Docker-образів
module "ecr" {
  source            = "./modules/ecr"
  ecr_name          = "lesson-5-ecr"
  scan_on_push      = true
  account_principal = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
}

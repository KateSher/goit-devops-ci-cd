terraform {
  backend "s3" {
    # bucket = "..." # Визначається через -backend-config під час init.
    key            = "lesson-db-module/terraform.tfstate"
    region         = "eu-north-1"
    dynamodb_table = "lesson-db-module-terraform-locks"
    use_lockfile   = true # Файл блокування в S3. Terraform перевіряє його разом із таблицею DynamoDB.
    encrypt        = true
  }
}

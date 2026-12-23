terraform {
  backend "s3" {
    # bucket = "..." # Визначається через -backend-config під час init.
    key            = "lesson-8-9/terraform.tfstate"
    region         = "eu-north-1"
    dynamodb_table = "lesson-8-9-terraform-locks"
    encrypt        = true
  }
}

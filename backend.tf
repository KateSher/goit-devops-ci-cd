terraform {
  backend "s3" {
    # bucket = "..." # Визначається через -backend-config під час init.
    key            = "lesson-7/terraform.tfstate"
    region         = "eu-north-1"
    dynamodb_table = "lesson-7-terraform-locks"
    encrypt        = true
  }
}

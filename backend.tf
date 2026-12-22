terraform {
  backend "s3" {
    # Ім'я бакета та, за потреби, регіон передаються через -backend-config під час init.
    key            = "lesson-5/terraform.tfstate"
    region         = "us-west-2"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}

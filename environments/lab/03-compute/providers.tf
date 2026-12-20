provider "aws" {
  region = "ap-southeast-2"
  default_tags {
    tags = {
      Project     = "tf-lab"
      Environment = "lab"
      Layer       = "03-compute"
      ManagedBy   = "Terraform"
    }
  }
}

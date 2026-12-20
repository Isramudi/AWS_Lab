provider "aws" {
  region = "ap-southeast-1"
  default_tags {
    tags = {
      Project     = "tf-lab"
      Environment = "lab"
      Layer       = "01-network"
      ManagedBy   = "Terraform"
    }
  }
}

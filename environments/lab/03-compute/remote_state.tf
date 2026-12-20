data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "tf-lab-state-sg-acc82856"
    key    = "lab/01-network/terraform.tfstate"
    region = "ap-southeast-1"
  }
}

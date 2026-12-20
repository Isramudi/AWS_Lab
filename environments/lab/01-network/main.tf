module "network" {
  source = "../../../modules/network"

  name_prefix     = "tf-lab"
  vpc_cidr        = "10.0.0.0/16"
  public_subnets  = ["10.0.0.0/20", "10.0.16.0/20"]
  private_subnets = ["10.0.64.0/19", "10.0.96.0/19"]
}

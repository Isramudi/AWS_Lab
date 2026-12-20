module "compute" {
  source = "../../../modules/compute"

  name_prefix     = "tf-lab"
  vpc_id          = data.terraform_remote_state.network.outputs.vpc_id
  public_subnets  = data.terraform_remote_state.network.outputs.public_subnets
  private_subnets = data.terraform_remote_state.network.outputs.private_subnets
}

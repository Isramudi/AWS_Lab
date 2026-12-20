# Terraform AWS Lab (Layered Architecture)

A hands-on Infrastructure as Code (IaC) learning project using **pure Terraform** on AWS (`ap-southeast-2`). It separates infrastructure into independent state layers so networking and compute can be planned, applied, and destroyed independently.

## Architecture Overview

```text
Internet
   │
   ▼ HTTP :80
[Public ALB]  (public subnets, tf-lab-alb-sg)
   │
   ▼ HTTP :80 (ALB SG only)
[ECS Fargate: nginx:alpine]  (private subnets, tf-lab-app-sg, assign_public_ip=false)
   ├── Outbound traffic ──► [Single NAT Gateway] ──► [IGW] ──► Internet
   ├── S3 access        ──► [S3 Gateway VPC Endpoint]
   └── Container logs   ──► [CloudWatch Logs: /ecs/tf-lab-nginx]

Remote State (S3 + native lockfile)
   └── s3://tf-lab-state-sg-acc82856
       ├── lab/01-network/terraform.tfstate
       └── lab/03-compute/terraform.tfstate  (reads 01-network outputs)
```

### What Gets Provisioned

| Layer / Module | Key Resources |
| --- | --- |
| `bootstrap/` | S3 bucket `tf-lab-state-sg-acc82856` with versioning enabled, `AES256` server-side encryption, and full public access block. |
| `modules/network/` (`01-network`) | VPC `10.0.0.0/16` via `terraform-aws-modules/vpc/aws` (`5.16.0`) across the first 2 available AZs, 2 public subnets (`10.0.0.0/20`, `10.0.16.0/20`), 2 private subnets (`10.0.64.0/19`, `10.0.96.0/19`), Internet Gateway, 1 shared NAT Gateway, DNS hostnames/support, and an S3 Gateway VPC Endpoint attached to the private route tables. |
| `modules/compute/` (`03-compute`) | Public Application Load Balancer (HTTP `80`, deletion protection disabled), IP target group (health check on `/`, deregistration delay `15s`), ALB & app security groups, CloudWatch Log Group (1-day retention), IAM task execution role (`AmazonECSTaskExecutionRolePolicy`), ECS cluster, Fargate task definition (`256` CPU / `512` MiB, `public.ecr.aws/nginx/nginx:alpine`), and ECS service (`desired_count = 1`) in private subnets. |

All resources in `01-network` and `03-compute` receive default tags: `Project=tf-lab`, `Environment=lab`, `ManagedBy=Terraform`, and `Layer=<layer-name>`.

## Repository Structure

```text
terraform-aws-lab/
├── .terraform-version              # Pinned Terraform version (1.10.5)
├── .gitignore                      # Ignores local .terraform/, state, plans, and secrets
├── Makefile                        # Helper commands for bootstrap and layered workflows
├── bootstrap/
│   └── main.tf                     # Remote state S3 bucket (local state, run once)
├── modules/
│   ├── network/                    # Reusable VPC + NAT + S3 Gateway Endpoint module
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── compute/                    # Reusable ALB + ECS Fargate module
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
└── environments/
    └── lab/
        ├── 01-network/             # Network layer (isolated remote state)
        │   ├── backend.tf
        │   ├── providers.tf
        │   ├── main.tf
        │   └── outputs.tf
        └── 03-compute/             # Compute layer (reads 01-network via remote state)
            ├── backend.tf
            ├── providers.tf
            ├── remote_state.tf
            ├── main.tf
            └── outputs.tf
```

## Prerequisites

1. **Terraform** `>= 1.10.0, < 2.0.0` (recommended: `1.10.5`, matching `.terraform-version`).
   - Terraform `1.10+` is required because both layers use native S3 state locking (`use_lockfile = true`).
2. **AWS CLI** configured with valid credentials and permissions to manage S3, VPC/EC2 networking, IAM, ELB, ECS, and CloudWatch Logs.
3. **GNU Make** (optional — every `make` target can also be run directly with `terraform -chdir=...`).

Verify your tooling and active AWS identity before deploying:

```bash
terraform version
aws sts get-caller-identity
```

## Configuration Notes

Before running `bootstrap` in a new AWS account, review and update these hardcoded values if needed:

- **S3 state bucket name** (must be globally unique across all AWS accounts): currently `tf-lab-state-sg-acc82856`.
  - If you change it, update it in all 4 files:
    - `bootstrap/main.tf`
    - `environments/lab/01-network/backend.tf`
    - `environments/lab/03-compute/backend.tf`
    - `environments/lab/03-compute/remote_state.tf`
- **AWS region**: currently `ap-southeast-2` (Sydney).
  - Note: the default bucket name contains `-sg-`, but the configured region is `ap-southeast-2`. Make sure the bucket is created in the same region configured in your backend and provider files.
  - To change the region, update:
    - `bootstrap/main.tf`
    - `environments/lab/01-network/backend.tf`
    - `environments/lab/01-network/providers.tf`
    - `environments/lab/03-compute/backend.tf`
    - `environments/lab/03-compute/providers.tf`
    - `environments/lab/03-compute/remote_state.tf`
- **Network settings**: adjust `name_prefix`, `vpc_cidr`, `public_subnets`, and `private_subnets` in `environments/lab/01-network/main.tf`.
- **Provider version**: `hashicorp/aws` is pinned to `5.82.2` across `bootstrap/` and both lab layers.

## Step-by-Step Deployment

### 1. Bootstrap Remote State (One-Time Setup)

Create the S3 bucket that stores Terraform state and lockfiles for all layers:

```bash
make bootstrap
```

This runs `terraform -chdir=bootstrap init` and `terraform -chdir=bootstrap apply`. Confirm the plan when prompted.

> **Important:** `bootstrap/` uses local Terraform state (`bootstrap/terraform.tfstate`). Keep it safe and do **not** commit state files to Git (they are already ignored by `.gitignore`).

### 2. Deploy Layer 1: Network (`01-network`)

Initialize the backend and modules, review the execution plan, and apply:

```bash
make init  LAYER=01-network
make plan  LAYER=01-network
make apply LAYER=01-network
```

Expected outputs:
- `vpc_id`
- `public_subnets`
- `private_subnets`

### 3. Deploy Layer 2: Compute (`03-compute`)

Initialize, review, and apply the compute layer. This layer automatically reads `vpc_id`, `public_subnets`, and `private_subnets` from `01-network` via `terraform_remote_state`:

```bash
make init  LAYER=03-compute
make plan  LAYER=03-compute
make apply LAYER=03-compute
```

### 4. Verify the Deployment

Retrieve the ALB URL and test it with `curl` (or open it in a browser):

```bash
ALB_URL=$(terraform -chdir=environments/lab/03-compute output -raw alb_url)
echo "$ALB_URL"
curl -i "$ALB_URL"
```

You should receive an `HTTP/1.1 200 OK` response serving the default Nginx welcome page.

> **Note:** Allow 1–2 minutes after `apply` finishes for the ECS Fargate task to pull the image, start, and pass the ALB health check on `/`.

To inspect container logs:

```bash
aws logs tail /ecs/tf-lab-nginx --region ap-southeast-2 --follow
```

## Makefile Reference

| Command | Description |
| --- | --- |
| `make fmt` | Recursively format all `.tf` files (`terraform fmt -recursive`). |
| `make bootstrap` | Initialize and apply `bootstrap/` to create the remote state S3 bucket. |
| `make init LAYER=<layer>` | Initialize Terraform for `environments/lab/<layer>` (default: `01-network`). |
| `make plan LAYER=<layer>` | Show the execution plan for the selected layer. |
| `make apply LAYER=<layer>` | Apply changes for the selected layer. |
| `make destroy LAYER=<layer>` | Destroy resources for the selected layer. |
| `make destroy-all` | Destroy `03-compute` first, then `01-network`, with `-auto-approve` (does **not** destroy `bootstrap/`). |

## Cleanup & Cost Awareness

This lab provisions billable AWS resources — primarily the **NAT Gateway**, **Application Load Balancer**, and **ECS Fargate task** (plus minimal CloudWatch Logs and S3 storage). Destroy the lab layers when you are finished:

```bash
# Destroy compute first, then network (runs with -auto-approve)
make destroy-all
```

To destroy interactively layer by layer instead:

```bash
make destroy LAYER=03-compute
make destroy LAYER=01-network
```

### Optional: Remove the Bootstrap State Bucket

`make destroy-all` intentionally keeps the S3 state bucket in `bootstrap/` so you do not lose state history accidentally. If you want to completely tear down the bucket as well:

1. Empty all objects and versions from the S3 bucket (because versioning is enabled).
2. Run:

```bash
terraform -chdir=bootstrap destroy
```

## Troubleshooting

- **Bucket name already exists / region mismatch error during `bootstrap` or `init`**: S3 bucket names are globally unique. Update `tf-lab-state-sg-acc82856` to a unique name and confirm the bucket region matches `ap-southeast-2` in all 4 files listed under [Configuration Notes](#configuration-notes).
- **Error reading remote state in `03-compute`**: Ensure `01-network` has been applied successfully first and that `bucket`, `key`, and `region` in `environments/lab/03-compute/remote_state.tf` match `environments/lab/01-network/backend.tf`.
- **Cannot destroy `01-network`**: Destroy `03-compute` first. ENIs, security groups, and the ALB created by `03-compute` depend on the VPC and subnets.
- **ALB returns `502` / `503` right after `apply`**: Wait for the ECS task to reach `RUNNING` state and pass target group health checks. Verify the task status in ECS or inspect `/ecs/tf-lab-nginx` in CloudWatch Logs.
- **Backend initialization required**: This repository does not include local `.terraform/` directories. Run `make init LAYER=<layer>` (or `terraform -chdir=bootstrap init`) on a fresh checkout or after changing backend settings.

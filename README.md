# Terraform AWS Lab (Layered Architecture)

Proyek pembelajaran Infrastructure as Code (IaC) menggunakan **pure Terraform** pada AWS region `ap-southeast-1`.

## Struktur Direktori

- `bootstrap/` — Membuat S3 bucket dengan versioning & enkripsi untuk remote state.
- `modules/network/` — Modul VPC `10.0.0.0/16` (2 AZ, Public/Private Subnets, IGW, 1 NAT Gateway, S3 Gateway Endpoint).
- `modules/compute/` — Modul Public ALB (HTTP 80) dan ECS Fargate (`nginx:alpine`) di private subnet.
- `environments/lab/01-network/` — Layer jaringan dengan remote state terpisah.
- `environments/lab/03-compute/` — Layer aplikasi yang membaca output jaringan lewat `terraform_remote_state`.

## Cara Menjalankan

```bash
# 1. Buat S3 bucket state (sekali di awal)
make bootstrap

# 2. Deploy Layer 1 (Network)
make init  LAYER=01-network
make plan  LAYER=01-network
make apply LAYER=01-network

# 3. Deploy Layer 2 (Compute)
make init  LAYER=03-compute
make plan  LAYER=03-compute
make apply LAYER=03-compute

# 4. Bersihkan seluruh resource setelah selesai belajar
make destroy-all
```
# AWS_Lab

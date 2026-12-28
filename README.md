# terraform-aws-platform

A reusable Terraform platform for AWS: a 3-tier VPC, an EKS cluster with IRSA, and a PostgreSQL RDS database, built as composable modules and deployed into separate **dev** and **prod** environments with remote state, state locking, and OIDC-based CI.

Personal portfolio project by Robert Mbeng (Senior DevOps / SRE) — built to production standards: no static AWS keys anywhere, no passwords in code, private subnets for anything that matters.

## What it builds

- **VPC** — 3 tiers across 2 AZs: public (load balancers, NAT), private (EKS nodes), and isolated database subnets with *no* internet route. VPC flow logs to CloudWatch.
- **EKS** — managed node group in the private subnets, control-plane logging, core add-ons (VPC CNI, kube-proxy, CoreDNS, EBS CSI), and **IRSA** so pods assume scoped IAM roles instead of using node credentials.
- **RDS PostgreSQL** — in the database subnets only, encrypted at rest, SSL enforced, automated backups with point-in-time recovery, master password managed by RDS in Secrets Manager.
- **IAM module** — a reusable least-privilege role/policy module, plus a worked example: the GitHub Actions CI role (OIDC trust, scoped to the state bucket and lock table).
- **Remote state** — S3 (versioned, KMS-encrypted, public access blocked) + DynamoDB locking, created once by a bootstrap root.

## Architecture

```mermaid
flowchart TB
    subgraph AWS["AWS account - one region, two AZs"]
        subgraph VPC["VPC (modules/vpc)"]
            subgraph PUB["Public subnets - tier 1"]
                IGW["Internet Gateway"]
                NAT["NAT Gateways"]
                ALB["Load Balancers"]
            end
            subgraph PRIV["Private subnets - tier 2"]
                EKS["EKS nodes (modules/eks)"]
            end
            subgraph DB["Database subnets - tier 3, no internet route"]
                RDS[("RDS PostgreSQL (modules/rds)")]
            end
        end
        CP["EKS control plane"]
        OIDC["OIDC provider (IRSA)"]
        S3["S3 state bucket"]
        DDB["DynamoDB lock table"]
        CW["CloudWatch Logs<br/>flow logs + control plane"]
    end

    IGW --> NAT
    NAT --> EKS
    ALB --> EKS
    EKS --> RDS
    CP --- EKS
    EKS -. IRSA .-> OIDC
    CP --> CW
    VPC --> CW
```

State flow: every environment root stores its state in the S3 bucket under its own key (`environments/dev/...`, `environments/prod/...`) and locks through the same DynamoDB table.

## Modules

| Module | What it does |
|---|---|
| `modules/vpc` | 3-tier VPC, IGW, per-AZ (or single) NAT gateways, route tables, DB subnet group, flow logs |
| `modules/eks` | EKS cluster, managed node group, OIDC provider for IRSA, add-ons, example IRSA role (EBS CSI) |
| `modules/rds` | PostgreSQL RDS: parameter group, security group, encryption, backups, Multi-AZ option |
| `modules/iam` | Reusable least-privilege role + policy module; `examples/ci-role` builds the GitHub Actions OIDC role |
| `modules/backend-bootstrap` | S3 state bucket (versioning, KMS, public-access block, TLS-only policy) + DynamoDB lock table |

## How to deploy

Prerequisites: Terraform >= 1.5, AWS CLI credentials with admin-equivalent access for the first bootstrap, an AWS account.

**1. Bootstrap the backend (once per account/region)**

```bash
cd bootstrap
terraform init
terraform apply
```

This uses local state on purpose — the bucket cannot hold its own state before it exists. Note the outputs (`state_bucket_name`, `lock_table_name`) and keep the local `terraform.tfstate` safe.

**2. Deploy dev**

```bash
cd ../environments/dev
cp terraform.tfvars.example terraform.tfvars   # adjust if needed
terraform init    # connects to the S3 backend from step 1
terraform plan
terraform apply
```

**3. Deploy prod**

```bash
cd ../environments/prod
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
```

**4. Use the cluster**

```bash
aws eks update-kubeconfig --name platform-prod-eks --region us-east-1
kubectl get nodes
```

## Design decisions

- **Remote state + DynamoDB locking.** Local state on one laptop is a single point of failure and cannot be shared. S3 versioning means a bad apply can be rolled back by restoring the previous state version; the lock table stops two applies from corrupting state at the same time.
- **IRSA over node credentials.** If pods use the worker node's IAM role, every pod on that node gets all of the node's permissions. With IRSA, each service account gets its own role scoped to exactly what it needs — the EBS CSI driver role in `modules/eks` is the worked example.
- **Private subnets for EKS nodes and RDS.** Nodes reach the internet out through NAT only; the database tier has no internet route at all and its security group only accepts connections from the EKS cluster security group.
- **OIDC over access keys in CI.** GitHub Actions exchanges a short-lived OIDC token for the CI role. There are no long-lived AWS keys stored in GitHub secrets to leak or rotate. The CI role itself is scoped to the state bucket, the lock table, and read-only plan actions (see `modules/iam/examples/ci-role`).
- **RDS-managed master password.** `manage_master_user_password = true` means RDS generates and rotates the master password in Secrets Manager. No password exists in Terraform code, tfvars, or CI logs.
- **Separate state keys per environment.** Dev and prod share the bucket and lock table but never the same state file, so a dev experiment cannot touch prod state.
- **Modules take inputs, roots make decisions.** Modules never hard-code environment values; dev/prod roots pass different sizes, NAT counts, and safety settings (deletion protection, final snapshots) into the same code.

## Dev vs prod

| Setting | Dev | Prod |
|---|---|---|
| NAT gateways | 1 shared | 1 per AZ |
| EKS nodes | 2 × t3.medium (max 3) | 3 × m5.large (max 6) |
| RDS | db.t3.medium, single-AZ | db.m5.large, **Multi-AZ** |
| Backups | 1 day | 7 days |
| Deletion protection | off | **on** |
| Final snapshot on destroy | skipped | taken |

## Cost notes

Rough monthly costs at low usage in us-east-1 — the EKS control plane (~$73/month per cluster) and NAT gateways (~$32/month each, plus data processing) are the fixed costs people forget. Dev's single NAT gateway exists specifically to halve that line. RDS and node costs scale with instance size; prod Multi-AZ doubles the RDS instance cost. Running both environments 24/7 lands in the low hundreds of dollars per month; `terraform destroy` on dev when not in use removes most of it. Always check the current AWS pricing pages before budgeting — prices change.

## CI

`.github/workflows/terraform.yml` runs on every PR: `fmt -check`, `init -backend=false` + `validate` for both environments, TFLint, and a Checkov security scan, followed by a dev plan. Credentials come from OIDC (`aws-actions/configure-aws-credentials` with `role-to-assume`) — no static keys. Apply runs only on merge to `main`, applies the exact saved plan file, and can be gated with GitHub Environment reviewers.

## Repo structure

```
terraform-aws-platform/
├── .github/workflows/terraform.yml   # fmt, validate, tflint, checkov, plan on PR; apply on merge
├── bootstrap/                        # one-time backend creation (local state)
├── docs/
│   └── interview-talk-track.md       # plain-language walkthrough of every design choice
├── environments/
│   ├── dev/                          # small + cheap: single NAT, single-AZ RDS
│   └── prod/                         # HA: per-AZ NAT, Multi-AZ RDS, deletion protection
└── modules/
    ├── backend-bootstrap/            # S3 state bucket + DynamoDB lock table
    ├── eks/                          # cluster, node group, IRSA, add-ons
    ├── iam/                          # reusable role/policy module (+ CI role example)
    ├── rds/                          # PostgreSQL RDS
    └── vpc/                          # 3-tier VPC
```

## Interview notes

See [docs/interview-talk-track.md](docs/interview-talk-track.md) for a plain-language explanation of the architecture and the reasoning behind each decision.

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.tags
  }
}

locals {
  environment = "prod"
  name        = "platform-${local.environment}"

  tags = {
    Project     = "terraform-aws-platform"
    Environment = local.environment
    ManagedBy   = "terraform"
  }
}

data "aws_availability_zones" "available" {
  #checkov:skip=CKV_AWS_394:locals slice the result to 2 AZs, so a new AZ cannot expand the set; pinning names would hardcode the region
  state = "available"

  # Pin to standard AZs so a new zone type cannot silently change the set.
  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source = "../../modules/vpc"

  name                 = local.name
  cidr_block           = var.vpc_cidr
  azs                  = local.azs
  public_subnet_cidrs  = [cidrsubnet(var.vpc_cidr, 8, 0), cidrsubnet(var.vpc_cidr, 8, 1)]
  private_subnet_cidrs = [cidrsubnet(var.vpc_cidr, 8, 10), cidrsubnet(var.vpc_cidr, 8, 11)]
  database_subnet_cidrs = [
    cidrsubnet(var.vpc_cidr, 8, 20),
    cidrsubnet(var.vpc_cidr, 8, 21)
  ]

  # Prod: one NAT gateway per AZ, so an AZ failure does not cut egress
  # for the surviving AZ. Dev uses a single shared NAT to save cost.
  single_nat_gateway = false

  tags = local.tags
}

module "eks" {
  source = "../../modules/eks"

  cluster_name    = "${local.name}-eks"
  cluster_version = var.cluster_version
  subnet_ids      = module.vpc.private_subnet_ids

  node_instance_types = var.node_instance_types
  node_desired_size   = var.node_desired_size
  node_min_size       = var.node_min_size
  node_max_size       = var.node_max_size

  tags = local.tags
}

module "rds" {
  source = "../../modules/rds"

  identifier              = "${local.name}-postgres"
  instance_class          = var.rds_instance_class
  multi_az                = var.rds_multi_az
  backup_retention_period = var.rds_backup_retention_period

  db_subnet_group_name = module.vpc.database_subnet_group_name
  vpc_id               = module.vpc.vpc_id

  # Only the EKS cluster security group may reach PostgreSQL.
  allowed_security_group_ids = [module.eks.cluster_security_group_id]

  # Prod safety: the database cannot be deleted by a stray destroy, and a
  # final snapshot is always taken first.
  deletion_protection = true
  skip_final_snapshot = false

  tags = local.tags
}

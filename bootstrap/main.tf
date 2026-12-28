# Bootstrap root - apply this FIRST, once per AWS account/region.
#
# It intentionally uses LOCAL state: the S3 bucket and DynamoDB table it
# creates cannot hold their own state before they exist. Keep the resulting
# terraform.tfstate somewhere safe (it is gitignored - never commit it).
#
# After this apply, copy the outputs into the backend blocks of
# environments/dev and environments/prod, then run `terraform init` there.

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "terraform-aws-platform"
      ManagedBy = "terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for the state bucket and lock table."
  type        = string
  default     = "us-east-1"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform remote state."
  type        = string
  default     = "mbeng-robert-terraform-state"
}

variable "lock_table_name" {
  description = "DynamoDB table name for state locking."
  type        = string
  default     = "terraform-locks"
}

module "backend" {
  source = "../modules/backend-bootstrap"

  bucket_name = var.state_bucket_name
  table_name  = var.lock_table_name

  tags = {
    Environment = "shared"
  }
}

output "state_bucket_name" {
  description = "Use as backend \"bucket\" in the environment roots."
  value       = module.backend.state_bucket_name
}

output "state_bucket_arn" {
  description = "Use in the CI role policy (modules/iam/examples/ci-role)."
  value       = module.backend.state_bucket_arn
}

output "lock_table_name" {
  description = "Use as backend \"dynamodb_table\" in the environment roots."
  value       = module.backend.lock_table_name
}

output "lock_table_arn" {
  description = "Use in the CI role policy (modules/iam/examples/ci-role)."
  value       = module.backend.lock_table_arn
}

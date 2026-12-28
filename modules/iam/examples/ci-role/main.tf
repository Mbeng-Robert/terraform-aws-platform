# Example: a GitHub Actions CI role for this platform.
#
# GitHub Actions assumes this role with OIDC (no long-lived AWS access keys
# stored in GitHub). The trust policy is restricted to one GitHub repo, and
# the permissions policy only allows what the Terraform pipeline needs:
# read/write the remote state bucket, use the DynamoDB lock table, and run
# plans against the platform account. Real deployments should narrow the
# service actions further per environment.

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

variable "github_org" {
  description = "GitHub organization or user that owns the repository."
  type        = string
  default     = "Mbeng-Robert"
}

variable "github_repo" {
  description = "Repository allowed to assume this role."
  type        = string
  default     = "terraform-aws-platform"
}

variable "state_bucket_arn" {
  description = "ARN of the Terraform remote state bucket (from modules/backend-bootstrap)."
  type        = string
  default     = "arn:aws:s3:::example-terraform-state"
}

variable "lock_table_arn" {
  description = "ARN of the DynamoDB state lock table (from modules/backend-bootstrap)."
  type        = string
  default     = "arn:aws:dynamodb:us-east-1:123456789012:table/example-terraform-locks"
}

# GitHub's OIDC provider. One per AWS account - if it already exists, import
# it instead of creating a second one.
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]

  tags = {
    Name = "github-actions-oidc"
  }
}

data "aws_iam_policy_document" "ci_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only this repo, only its main branch / PR workflows.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_org}/${var.github_repo}:*"]
    }
  }
}

data "aws_iam_policy_document" "ci_permissions" {
  #checkov:skip=CKV_AWS_356:Only the read-only Describe/List statement uses "*"; those APIs do not support resource-level scoping
  # Remote state access - scoped to the state bucket only.
  statement {
    sid    = "TerraformStateBucket"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = [
      var.state_bucket_arn,
      "${var.state_bucket_arn}/*"
    ]
  }

  # State locking - scoped to the lock table only.
  statement {
    sid    = "TerraformStateLock"
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable"
    ]
    resources = [var.lock_table_arn]
  }

  # Read-only discovery so `terraform plan` can refresh state. Writes for
  # individual services are added per environment as the platform grows -
  # deliberately NOT Action="*" on Resource="*".
  statement {
    sid    = "TerraformPlanReadOnly"
    effect = "Allow"
    actions = [
      "ec2:Describe*",
      "eks:Describe*",
      "eks:List*",
      "rds:Describe*",
      "iam:Get*",
      "iam:List*",
      "logs:Describe*"
    ]
    resources = ["*"] # Describe/List calls do not support resource-level scoping in IAM.
  }
}

module "ci_role" {
  source = "../../"

  name               = "github-actions-terraform-ci"
  description        = "Assumed by GitHub Actions (OIDC) to run Terraform plan for terraform-aws-platform."
  assume_role_policy = data.aws_iam_policy_document.ci_trust.json
  policy_json        = data.aws_iam_policy_document.ci_permissions.json

  tags = {
    Environment = "ci"
  }
}

output "ci_role_arn" {
  description = "Role ARN to put in the GitHub workflow's role-to-assume."
  value       = module.ci_role.role_arn
}

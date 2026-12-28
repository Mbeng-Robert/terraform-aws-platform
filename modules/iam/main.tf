# Reusable least-privilege IAM role module.
#
# The caller supplies the trust policy and (optionally) a permissions policy
# as JSON built from aws_iam_policy_document data sources. That keeps every
# permission readable in code review - no wildcard policies hidden in strings.

resource "aws_iam_role" "this" {
  name                 = var.name
  description          = var.description != "" ? var.description : null
  path                 = var.path
  assume_role_policy   = var.assume_role_policy
  max_session_duration = var.max_session_duration

  tags = merge(var.tags, {
    Module = "iam"
  })
}

resource "aws_iam_policy" "this" {
  count = var.policy_json != null ? 1 : 0

  name        = var.name
  description = var.description != "" ? var.description : null
  path        = var.path
  policy      = var.policy_json

  tags = merge(var.tags, {
    Module = "iam"
  })
}

resource "aws_iam_role_policy_attachment" "custom" {
  count = var.policy_json != null ? 1 : 0

  role       = aws_iam_role.this.name
  policy_arn = aws_iam_policy.this[0].arn
}

resource "aws_iam_role_policy_attachment" "managed" {
  for_each = toset(var.managed_policy_arns)

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

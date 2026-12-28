# Backend bootstrap - run this ONCE per account/region with local state,
# before any environment root configures its S3 backend.
#
# It creates the two things the S3 backend needs:
#   1. An S3 bucket for the state files (versioned, encrypted, private)
#   2. A DynamoDB table for state locking
#
# Chicken-and-egg rule: this module cannot store its own state in the bucket
# it creates, so its (small) local state file is kept safe and committed
# nowhere - protect it like a credential.

locals {
  common_tags = merge(var.tags, {
    Module = "backend-bootstrap"
  })
}

resource "aws_s3_bucket" "state" {
  #checkov:skip=CKV_AWS_144:State bucket is single-region by design; versioning is the rollback mechanism
  #checkov:skip=CKV2_AWS_62:No event consumers for state objects; notifications would be noise
  #checkov:skip=CKV_AWS_18:Access logging would need a second log bucket; CloudTrail covers API audit
  bucket        = var.bucket_name
  force_destroy = var.force_destroy

  tags = merge(local.common_tags, {
    Name = var.bucket_name
  })

  lifecycle {
    prevent_destroy = true
  }
}

# Versioning is non-negotiable for state: every apply keeps the previous
# state object, so a bad apply can be rolled back by restoring a version.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Deny any non-TLS access to the state bucket.
resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource = [
        aws_s3_bucket.state.arn,
        "${aws_s3_bucket.state.arn}/*"
      ]
      Condition = {
        Bool = {
          "aws:SecureTransport" = "false"
        }
      }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# Expire old state versions after 90 days; current version never expires.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-noncurrent-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_dynamodb_table" "locks" {
  #checkov:skip=CKV_AWS_119:Lock table holds no data beyond lock IDs; AWS-managed encryption is proportionate
  name         = var.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled = true
  }

  tags = merge(local.common_tags, {
    Name = var.table_name
  })

  lifecycle {
    prevent_destroy = true
  }
}

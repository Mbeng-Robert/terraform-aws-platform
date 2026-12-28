output "state_bucket_name" {
  description = "Name of the S3 bucket for Terraform remote state. Use as the backend \"bucket\" value."
  value       = aws_s3_bucket.state.bucket
}

output "state_bucket_arn" {
  description = "ARN of the S3 state bucket (for the CI role policy - see modules/iam/examples/ci-role)."
  value       = aws_s3_bucket.state.arn
}

output "lock_table_name" {
  description = "Name of the DynamoDB state lock table. Use as the backend \"dynamodb_table\" value."
  value       = aws_dynamodb_table.locks.name
}

output "lock_table_arn" {
  description = "ARN of the DynamoDB lock table (for the CI role policy - see modules/iam/examples/ci-role)."
  value       = aws_dynamodb_table.locks.arn
}

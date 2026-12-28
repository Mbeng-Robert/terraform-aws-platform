variable "bucket_name" {
  description = "Globally unique name for the S3 bucket that will hold Terraform remote state."
  type        = string
}

variable "table_name" {
  description = "Name of the DynamoDB table used for state locking."
  type        = string
  default     = "terraform-locks"
}

variable "force_destroy" {
  description = "Allow destroying the state bucket even when it contains objects. Keep false - state history is your recovery path."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

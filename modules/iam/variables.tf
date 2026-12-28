variable "name" {
  description = "Name of the IAM role (and of the inline customer-managed policy, when one is created)."
  type        = string
}

variable "description" {
  description = "Description for the role and policy."
  type        = string
  default     = ""
}

variable "assume_role_policy" {
  description = "JSON trust policy for the role. Build it with aws_iam_policy_document in the caller so the trust relationship stays visible and reviewable."
  type        = string
}

variable "policy_json" {
  description = "Optional JSON permissions policy. When set, a customer-managed policy is created and attached. Keep it least-privilege: specific actions on specific resources, no \"*\" on \"*\"."
  type        = string
  default     = null
}

variable "managed_policy_arns" {
  description = "Optional list of existing policy ARNs (AWS-managed or customer-managed) to attach to the role."
  type        = list(string)
  default     = []
}

variable "max_session_duration" {
  description = "Maximum session duration in seconds for the role."
  type        = number
  default     = 3600
}

variable "path" {
  description = "IAM path for the role and policy."
  type        = string
  default     = "/"
}

variable "tags" {
  description = "Tags applied to the role and policy."
  type        = map(string)
  default     = {}
}

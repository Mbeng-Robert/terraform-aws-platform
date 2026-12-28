variable "aws_region" {
  description = "AWS region for this environment."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the prod VPC. Different from dev so the two VPCs can be peered later without overlap."
  type        = string
  default     = "10.1.0.0/16"
}

variable "cluster_version" {
  description = "Kubernetes version for the prod EKS cluster."
  type        = string
  default     = "1.30"
}

variable "node_instance_types" {
  description = "Instance types for the prod node group - larger than dev for real workloads."
  type        = list(string)
  default     = ["m5.large"]
}

variable "node_desired_size" {
  description = "Desired nodes in prod (at least one per AZ, plus headroom)."
  type        = number
  default     = 3
}

variable "node_min_size" {
  description = "Minimum nodes in prod."
  type        = number
  default     = 3
}

variable "node_max_size" {
  description = "Maximum nodes in prod."
  type        = number
  default     = 6
}

variable "rds_instance_class" {
  description = "RDS instance class in prod."
  type        = string
  default     = "db.m5.large"
}

variable "rds_multi_az" {
  description = "Multi-AZ in prod - on. A synchronous standby takes over automatically on failure."
  type        = bool
  default     = true
}

variable "rds_backup_retention_period" {
  description = "Backup retention days in prod (point-in-time recovery window)."
  type        = number
  default     = 7
}

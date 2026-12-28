variable "aws_region" {
  description = "AWS region for this environment."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the dev VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "cluster_version" {
  description = "Kubernetes version for the dev EKS cluster."
  type        = string
  default     = "1.30"
}

variable "node_instance_types" {
  description = "Instance types for the dev node group - kept small and cheap."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  description = "Desired nodes in dev."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum nodes in dev."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum nodes in dev."
  type        = number
  default     = 3
}

variable "rds_instance_class" {
  description = "RDS instance class in dev."
  type        = string
  default     = "db.t3.medium"
}

variable "rds_multi_az" {
  description = "Multi-AZ in dev - off by default to save cost."
  type        = bool
  default     = false
}

variable "rds_backup_retention_period" {
  description = "Backup retention days in dev."
  type        = number
  default     = 1
}

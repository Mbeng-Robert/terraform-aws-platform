variable "identifier" {
  description = "Unique identifier for the RDS instance (e.g. \"platform-dev-postgres\")."
  type        = string
}

variable "engine_version" {
  description = "PostgreSQL engine version."
  type        = string
  default     = "16.4"
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.medium"
}

variable "allocated_storage" {
  description = "Allocated storage in GiB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Upper limit for storage autoscaling in GiB. 0 disables autoscaling."
  type        = number
  default     = 100
}

variable "db_name" {
  description = "Name of the initial database created on the instance."
  type        = string
  default     = "app"
}

variable "username" {
  description = "Master username. The master password is managed by RDS in Secrets Manager (manage_master_user_password), so no password variable ever exists in Terraform code or state-adjacent files."
  type        = string
  default     = "app_admin"
}

variable "multi_az" {
  description = "Deploy a synchronous standby in a second AZ. True in prod, optional in dev."
  type        = bool
  default     = false
}

variable "db_subnet_group_name" {
  description = "Name of the DB subnet group (from modules/vpc) - places the instance in the isolated database subnets."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID, used to create the instance security group."
  type        = string
}

variable "allowed_security_group_ids" {
  description = "Security group IDs allowed to connect to PostgreSQL (e.g. the EKS cluster/node security groups). Nothing else can reach the database."
  type        = list(string)
  default     = []
}

variable "allowed_cidr_blocks" {
  description = "Additional CIDR blocks allowed to connect (keep empty unless there is a specific, documented reason)."
  type        = list(string)
  default     = []
}

variable "port" {
  description = "PostgreSQL port."
  type        = number
  default     = 5432
}

variable "backup_retention_period" {
  description = "Days to retain automated backups (enables point-in-time recovery)."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Protect the instance from accidental deletion. True in prod."
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on destroy. True is convenient for dev only - prod should take a final snapshot."
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Apply changes immediately instead of during the next maintenance window."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

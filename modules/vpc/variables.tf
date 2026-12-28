variable "name" {
  description = "Name prefix for all VPC resources (e.g. \"platform-dev\")."
  type        = string
}

variable "cidr_block" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones to spread subnets across. Use at least two."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the public subnets (one per AZ, same order as azs). Tier 1: load balancers, NAT gateways."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for the private application subnets (one per AZ, same order as azs). Tier 2: EKS nodes and app workloads."
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for the isolated database subnets (one per AZ, same order as azs). Tier 3: RDS. No internet route."
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "Use one shared NAT gateway instead of one per AZ. Cheaper for dev; per-AZ NAT is the production default because a single NAT is an AZ single point of failure."
  type        = bool
  default     = false
}

variable "enable_flow_logs" {
  description = "Send VPC flow logs to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "Retention in days for the VPC flow log group."
  type        = number
  default     = 365
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

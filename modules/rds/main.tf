locals {
  common_tags = merge(var.tags, {
    Module = "rds"
  })

  parameter_group_family = "postgres${split(".", var.engine_version)[0]}"
}

# ---------------------------------------------------------------------------
# Parameter group - explicit, reviewable database settings
# ---------------------------------------------------------------------------

resource "aws_db_parameter_group" "this" {
  name        = "${var.identifier}-params"
  family      = local.parameter_group_family
  description = "PostgreSQL parameters for ${var.identifier}"

  parameter {
    name  = "log_min_duration_statement"
    value = "1000" # log statements that run longer than 1s
  }

  parameter {
    name  = "log_statement"
    value = "ddl"
  }

  parameter {
    name         = "rds.force_ssl"
    value        = "1"
    apply_method = "pending-reboot"
  }

  tags = local.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

# ---------------------------------------------------------------------------
# Security group - only the workloads that need the database can reach it
# ---------------------------------------------------------------------------

resource "aws_security_group" "this" {
  name        = "${var.identifier}-rds"
  description = "PostgreSQL access for ${var.identifier}"
  vpc_id      = var.vpc_id

  tags = merge(local.common_tags, {
    Name = "${var.identifier}-rds"
  })
}

resource "aws_vpc_security_group_ingress_rule" "from_security_groups" {
  for_each = toset(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.this.id
  description                  = "PostgreSQL from allowed workload security group"
  ip_protocol                  = "tcp"
  from_port                    = var.port
  to_port                      = var.port
  referenced_security_group_id = each.value
}

resource "aws_vpc_security_group_ingress_rule" "from_cidrs" {
  for_each = toset(var.allowed_cidr_blocks)

  security_group_id = aws_security_group.this.id
  description       = "PostgreSQL from allowed CIDR"
  ip_protocol       = "tcp"
  from_port         = var.port
  to_port           = var.port
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "none" {
  # RDS does not need outbound internet access; keep a single explicit rule
  # for VPC-local traffic only.
  security_group_id = aws_security_group.this.id
  description       = "VPC-local only"
  ip_protocol       = "-1"
  cidr_ipv4         = "10.0.0.0/8"
}

# Enhanced Monitoring role - RDS assumes it to publish OS metrics.
resource "aws_iam_role" "rds_monitoring" {
  name = "${var.identifier}-rds-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ---------------------------------------------------------------------------
# Instance
# ---------------------------------------------------------------------------

resource "aws_db_instance" "this" {
  #checkov:skip=CKV_AWS_157:Multi-AZ is environment-controlled (prod true, dev single-AZ for cost)
  #checkov:skip=CKV_AWS_293:Deletion protection is environment-controlled (prod true, dev teardown-friendly)
  #checkov:skip=CKV_AWS_354:Performance Insights uses AWS-managed encryption; a CMK is optional hardening
  identifier = var.identifier

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.username
  # The master password is generated and rotated by RDS in Secrets Manager.
  # It never appears in Terraform code, tfvars, or CI logs.
  manage_master_user_password = true

  multi_az               = var.multi_az
  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = [aws_security_group.this.id]
  parameter_group_name   = aws_db_parameter_group.this.name
  port                   = var.port

  publicly_accessible = false

  iam_database_authentication_enabled = true
  auto_minor_version_upgrade          = true
  monitoring_interval                 = 60
  monitoring_role_arn                 = aws_iam_role.rds_monitoring.arn

  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:30-sun:05:30"

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.identifier}-final"
  copy_tags_to_snapshot     = true
  apply_immediately         = var.apply_immediately

  performance_insights_enabled          = true
  performance_insights_retention_period = 7
  enabled_cloudwatch_logs_exports       = ["postgresql", "upgrade"]

  tags = local.common_tags
}

locals {
  # Mandatory tags merged with caller-supplied tags (caller wins).
  tags = merge(
    {
      ManagedBy = "terraform"
    },
    var.tags,
  )
}

resource "aws_db_instance" "this" {
  identifier     = var.identifier
  engine         = var.engine
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage > 0 ? var.max_allocated_storage : null

  db_name  = var.db_name
  username = var.username

  # When no password is supplied, let RDS manage it in Secrets Manager.
  manage_master_user_password = var.password == null ? true : null
  password                    = var.password

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = var.vpc_security_group_ids
  multi_az               = var.multi_az
  publicly_accessible    = var.publicly_accessible
  parameter_group_name   = local.is_postgres ? aws_db_parameter_group.logging[0].name : null

  performance_insights_enabled    = var.performance_insights_enabled
  performance_insights_kms_key_id = var.performance_insights_enabled ? var.performance_insights_kms_key_id : null
  monitoring_interval             = var.monitoring_interval
  monitoring_role_arn             = local.monitoring_enabled ? aws_iam_role.monitoring[0].arn : null

  storage_encrypted = var.storage_encrypted
  kms_key_id        = var.kms_key_id

  backup_retention_period   = var.backup_retention_period
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.identifier}-final"

  iam_database_authentication_enabled = var.iam_database_authentication_enabled
  copy_tags_to_snapshot               = true
  auto_minor_version_upgrade          = true

  enabled_cloudwatch_logs_exports = var.enabled_cloudwatch_logs_exports

  tags = local.tags
}

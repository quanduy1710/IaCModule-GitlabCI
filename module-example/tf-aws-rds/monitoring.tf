locals {
  # Postgres major version drives the parameter-group family (e.g. "postgres15").
  is_postgres        = var.engine == "postgres"
  parameter_family   = "${var.engine}${split(".", var.engine_version)[0]}"
  monitoring_enabled = var.monitoring_interval > 0
}

# IAM role that RDS Enhanced Monitoring assumes to publish OS metrics.
resource "aws_iam_role" "monitoring" {
  count = local.monitoring_enabled ? 1 : 0

  name_prefix = "${var.identifier}-rds-mon-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })

  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "monitoring" {
  count = local.monitoring_enabled ? 1 : 0

  role       = aws_iam_role.monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Query logging for Postgres instances (statement + slow-query logging), so the
# exported "postgresql" CloudWatch log group actually contains query activity.
resource "aws_db_parameter_group" "logging" {
  count = local.is_postgres ? 1 : 0

  name_prefix = "${var.identifier}-logging-"
  family      = local.parameter_family

  parameter {
    name  = "log_statement"
    value = "ddl"
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000" # log statements slower than 1s
  }

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

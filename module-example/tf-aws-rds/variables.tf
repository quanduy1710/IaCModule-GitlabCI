variable "identifier" {
  description = "Unique identifier for the RDS instance."
  type        = string
}

variable "engine" {
  description = "Database engine to use (e.g. postgres, mysql)."
  type        = string
  default     = "postgres"
}

variable "engine_version" {
  description = "Engine version to run."
  type        = string
  default     = "15.5"
}

variable "instance_class" {
  description = "Instance class for the DB (e.g. db.t3.micro)."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "Allocated storage in GiB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Upper limit for storage autoscaling in GiB. Set to 0 to disable."
  type        = number
  default     = 100
}

variable "db_name" {
  description = "Name of the initial database to create. Null to skip."
  type        = string
  default     = null
}

variable "username" {
  description = "Master username for the DB."
  type        = string
}

variable "password" {
  description = "Master password. Leave null to let RDS manage it in Secrets Manager (recommended)."
  type        = string
  sensitive   = true
  default     = null
}

variable "subnet_ids" {
  description = "List of subnet IDs for the DB subnet group."
  type        = list(string)
}

variable "subnet_group_name" {
  description = "Name for the DB subnet group. Defaults to \"<identifier>-sng\"."
  type        = string
  default     = null
}

variable "vpc_security_group_ids" {
  description = "List of VPC security group IDs to attach to the instance."
  type        = list(string)
  default     = []
}

variable "multi_az" {
  description = "Whether to deploy a Multi-AZ standby. Defaults to true; set to false only for non-critical environments."
  type        = bool
  default     = true
}

variable "performance_insights_enabled" {
  description = "Whether Performance Insights is enabled."
  type        = bool
  default     = true
}

variable "performance_insights_kms_key_id" {
  description = "KMS key ARN to encrypt Performance Insights data. Null uses the default AWS-managed key."
  type        = string
  default     = null
}

variable "monitoring_interval" {
  description = "Enhanced Monitoring interval in seconds. 0 disables Enhanced Monitoring; the module creates the required IAM monitoring role when enabled."
  type        = number
  default     = 60

  validation {
    condition     = contains([0, 1, 5, 10, 15, 30, 60], var.monitoring_interval)
    error_message = "monitoring_interval must be one of 0, 1, 5, 10, 15, 30, 60."
  }
}

variable "publicly_accessible" {
  description = "Whether the instance is publicly accessible. Keep false."
  type        = bool
  default     = false
}

variable "storage_encrypted" {
  description = "Whether storage is encrypted at rest."
  type        = bool
  default     = true
}

variable "kms_key_id" {
  description = "ARN of the KMS key for storage encryption. Null uses the default AWS-managed key."
  type        = string
  default     = null
}

variable "backup_retention_period" {
  description = "Number of days to retain automated backups (>= 1 to keep backups enabled)."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Whether deletion protection is enabled."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Whether to skip the final snapshot on destroy."
  type        = bool
  default     = false
}

variable "iam_database_authentication_enabled" {
  description = "Whether IAM database authentication is enabled."
  type        = bool
  default     = true
}

variable "enabled_cloudwatch_logs_exports" {
  description = "List of log types to export to CloudWatch."
  type        = list(string)
  default     = ["postgresql", "upgrade"]
}

variable "tags" {
  description = "Tags to apply to all resources."
  type        = map(string)
  default     = {}
}

output "db_endpoint" {
  description = "RDS connection endpoint."
  value       = module.rds.db_instance_endpoint
}

output "db_secret_arn" {
  description = "Secrets Manager ARN holding the managed master password."
  value       = module.rds.master_user_secret_arn
}

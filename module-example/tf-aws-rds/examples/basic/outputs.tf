output "endpoint" {
  description = "RDS connection endpoint."
  value       = module.rds.db_instance_endpoint
}

output "instance_arn" {
  description = "RDS instance ARN."
  value       = module.rds.db_instance_arn
}

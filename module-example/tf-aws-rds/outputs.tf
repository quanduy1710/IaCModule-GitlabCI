output "db_instance_id" {
  description = "The RDS instance identifier."
  value       = aws_db_instance.this.id
}

output "db_instance_arn" {
  description = "The ARN of the RDS instance."
  value       = aws_db_instance.this.arn
}

output "db_instance_endpoint" {
  description = "Connection endpoint in address:port format."
  value       = aws_db_instance.this.endpoint
}

output "db_instance_address" {
  description = "The hostname of the RDS instance."
  value       = aws_db_instance.this.address
}

output "db_instance_port" {
  description = "The port the RDS instance is listening on."
  value       = aws_db_instance.this.port
}

output "db_subnet_group_id" {
  description = "The name of the DB subnet group."
  value       = aws_db_subnet_group.this.id
}

output "master_user_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the managed master password (null if a password was supplied)."
  value       = try(aws_db_instance.this.master_user_secret[0].secret_arn, null)
}

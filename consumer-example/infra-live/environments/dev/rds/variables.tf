variable "region" {
  description = "AWS region for this environment."
  type        = string
  default     = "ap-southeast-1"
}

variable "subnet_ids" {
  description = "Private subnet IDs for the RDS subnet group (>= 2 AZs)."
  type        = list(string)
}

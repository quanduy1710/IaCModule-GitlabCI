variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "ap-southeast-1"
}

variable "subnet_ids" {
  description = "Subnet IDs for the DB subnet group (at least two AZs)."
  type        = list(string)
}

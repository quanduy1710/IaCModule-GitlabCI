provider "aws" {
  region = var.region
}

module "rds" {
  source = "../../"

  identifier     = "example-orders-db"
  engine         = "postgres"
  engine_version = "15.5"
  instance_class = "db.t3.micro"

  username   = "appuser"
  subnet_ids = var.subnet_ids

  multi_az            = false
  deletion_protection = true

  tags = {
    Environment = "dev"
    Owner       = "platform"
  }
}

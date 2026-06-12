provider "aws" {
  region = var.region
}

# Consumes the published tf-aws-rds module from the private registry.
# For GitLab registry: source = "gitlab.example.com/<root-namespace>/rds/aws"
# For TFE registry:    source = "app.terraform.io/<org>/rds/aws"
module "rds" {
  source  = "app.terraform.io/my-org/rds/aws"
  version = "~> 1.0"

  identifier     = "dev-orders-db"
  engine_version = "15.5"
  instance_class = "db.t3.micro"

  username   = "appuser"
  subnet_ids = var.subnet_ids

  multi_az            = false
  deletion_protection = false # dev

  tags = {
    Environment = "dev"
    Owner       = "platform"
  }
}

resource "aws_db_subnet_group" "this" {
  name       = coalesce(var.subnet_group_name, "${var.identifier}-sng")
  subnet_ids = var.subnet_ids

  tags = local.tags
}

# Tells RDS which subnets it may live in. Without one, RDS falls back to the
# default VPC. Needs 2+ AZs even for single-AZ RDS: it's where RDS can be
# restored to (single-AZ) or keep its standby (Multi-AZ).
resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids

  tags = {
    Name = var.name
  }
}

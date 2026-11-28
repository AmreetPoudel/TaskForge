# One route table with a single default route (cidr_block -> target).
# Set EXACTLY ONE target: gateway_id (IGW, public table) or nat_gateway_id
# (NAT, private table). The other stays null, and Terraform omits null arguments.
resource "aws_route_table" "this" {
  vpc_id = var.vpc_id

  route {
    cidr_block     = var.cidr_block
    gateway_id     = var.gateway_id
    nat_gateway_id = var.nat_gateway_id
  }

  tags = {
    Name = var.name
  }
}

# Link the route table to each subnet in var.subnet_ids.
# Associations are separate AWS objects (own ID), one per subnet,
# so count = number of subnets; count.index picks each subnet in turn.
resource "aws_route_table_association" "this" {
  count          = length(var.subnet_ids)
  subnet_id      = var.subnet_ids[count.index]
  route_table_id = aws_route_table.this.id
}

# The security group itself: just a container for rules.
resource "aws_security_group" "this" {
  name        = var.name
  description = "Managed by Terraform: ${var.name}"
  vpc_id      = var.vpc_id

  tags = {
    Name = var.name
  }
}

# One inbound rule per item in var.ingress_rules (count = number of rules).
# Separate rule resources (not inline ingress {} blocks), as the AWS provider
# docs recommend: each rule is its own object, changing one doesn't touch others.
resource "aws_vpc_security_group_ingress_rule" "this" {
  count = length(var.ingress_rules)

  security_group_id            = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = var.ingress_rules[count.index].port
  to_port                      = var.ingress_rules[count.index].port
  cidr_ipv4                    = var.ingress_rules[count.index].cidr         # null if not set
  referenced_security_group_id = var.ingress_rules[count.index].source_sg_id # null if not set
  description                  = var.ingress_rules[count.index].description
}

# Allow all outbound. SGs are stateful: replies to allowed inbound traffic go
# out automatically; this rule is for NEW connections the task starts itself
# (pull image from ECR, poll SQS, write logs).
# count = 1 if true, 0 if false: a common Terraform "on/off switch" pattern.
resource "aws_vpc_security_group_egress_rule" "all" {
  count = var.allow_all_egress ? 1 : 0

  security_group_id = aws_security_group.this.id
  ip_protocol       = "-1" # -1 = all protocols, all ports
  cidr_ipv4         = "0.0.0.0/0"
  description       = "Allow all outbound"
}

output "nat_gateway_id" {
  value       = aws_nat_gateway.this.id
  description = "ID of the NAT gateway."
}

output "public_ip" {
  value       = aws_eip.this.public_ip
  description = "Public IP the private subnets appear as on the internet."
}

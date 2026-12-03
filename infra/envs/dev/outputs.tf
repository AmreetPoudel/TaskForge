output "alb_url" {
  value       = "http://${module.alb.dns_name}"
  description = "Open this in the browser."
}

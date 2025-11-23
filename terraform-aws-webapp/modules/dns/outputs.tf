output "zone_id" {
  description = "Route53 zone ID"
  value = data.aws_route53_zone.main.zone_id
}

output "nameservers" {
  description = "Route53 nameservers for domain delegation"
  value       = data.aws_route53_zone.main.name_servers
}

output "certificate_arn" {
  description = "ACM certificate ARN"
  value       = aws_acm_certificate_validation.main.certificate_arn
}

output "certificate_domain" {
  description = "ACM certificate domain"
  value       = aws_acm_certificate.main.domain_name
}

output "nlb_dns_name" {
  value       = try(module.nlb[0].nlb_dns_name, "")
  description = "DNS name of the network load balancer (NLB)."
}

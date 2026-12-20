# Minimal example referenced from docs/05-infrastructure-as-code/02-terraform/
terraform {
  required_version = ">= 1.6"
}

variable "region" {
  type    = string
  default = "us-east-1"
}

output "region" {
  value = var.region
}

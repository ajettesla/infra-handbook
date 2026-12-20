# Minimal example referenced from 05-infrastructure-as-code/configs/terraform/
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

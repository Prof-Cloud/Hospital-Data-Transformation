
# Used to identify the AWS account running Terraform.
data "aws_caller_identity" "current" {}

# Prefix for all project resources.
locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# Account-level Lake Formation settings are managed separately by an authorized bootstrap administrator.

# Used to make bucket names unique across all of AWS.
data "aws_caller_identity" "current" {}

# Start of every resource name, for example -dev.
locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

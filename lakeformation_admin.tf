# Configure the current Terraform execution identity
# as a Lake Formation administrator.
resource "aws_lakeformation_data_lake_settings" "main" {
  catalog_id = data.aws_caller_identity.current.account_id

  # Automatically register the current IAM identity.
  # Avoid hardcoding IAM usernames or role ARNs.
  admins = [
    data.aws_caller_identity.current.arn
  ]

  # Do not enable legacy IAM_ALLOWED_PRINCIPALS defaults.
  # Database and table permissions are managed explicitly
  # through aws_lakeformation_permissions resources.
}

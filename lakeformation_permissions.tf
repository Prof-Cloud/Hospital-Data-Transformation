
# Grant the Terraform execution identity permissions on the curated database.
resource "aws_lakeformation_permissions" "database" {
  principal = data.aws_caller_identity.current.arn

  permissions = [
    "DESCRIBE",
    "ALTER",
    "DROP",
    "CREATE_TABLE"
  ]

  database {
    name       = aws_glue_catalog_database.curated.name
    catalog_id = data.aws_caller_identity.current.account_id
  }

  # Ensure Lake Formation administrator settings and database exist first.
  depends_on = [
    aws_lakeformation_data_lake_settings.main,
    aws_glue_catalog_database.curated
  ]
}

# Grant the Terraform execution identity full permissions on existing
# and future tables in the curated database.
resource "aws_lakeformation_permissions" "tables" {
  principal   = data.aws_caller_identity.current.arn
  permissions = ["ALL"]

  table {
    database_name = aws_glue_catalog_database.curated.name
    catalog_id    = data.aws_caller_identity.current.account_id
    wildcard      = true
  }

  # Ensure database permissions are established first.
  depends_on = [
    aws_lakeformation_permissions.database
  ]
}

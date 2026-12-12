# Grant Terraform permissions on the existing curated database.
resource "aws_lakeformation_permissions" "database" {
  principal = var.lakeformation_principal_arn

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
}

# Grant Terraform full permissions on all tables.
resource "aws_lakeformation_permissions" "tables" {
  principal   = var.lakeformation_principal_arn
  permissions = ["ALL"]

  table {
    database_name = aws_glue_catalog_database.curated.name
    catalog_id    = data.aws_caller_identity.current.account_id
    wildcard      = true
  }

  depends_on = [
    aws_lakeformation_permissions.database
  ]
}
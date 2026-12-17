
# Identify the AWS account and identity executing Terraform.
data "aws_iam_session_context" "current" {
  arn = data.aws_caller_identity.current.arn
}

# Role that Lake Formation assumes to access the curated S3 bucket.
resource "aws_iam_role" "lake_formation" {
  name = "${local.name_prefix}-lake-formation"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "lakeformation.amazonaws.com"
        }
      }
    ]
  })
}

# Allow Lake Formation to read and write curated data.
resource "aws_iam_role_policy" "lake_formation" {
  name = "${local.name_prefix}-lake-formation"
  role = aws_iam_role.lake_formation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.curated.arn,
          "${aws_s3_bucket.curated.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:Encrypt"
        ]
        Resource = aws_kms_key.main.arn
      }
    ]
  })
}

# Register the curated S3 bucket with Lake Formation.
resource "aws_lakeformation_resource" "curated" {
  arn      = aws_s3_bucket.curated.arn
  role_arn = aws_iam_role.lake_formation.arn
}

# Allow the metrics Lambda to discover the curated database.
resource "aws_lakeformation_permissions" "metrics_database" {
  principal   = aws_iam_role.metrics_api.arn
  permissions = ["DESCRIBE"]

  database {
    name       = aws_glue_catalog_database.curated.name
    catalog_id = data.aws_caller_identity.current.account_id
  }

  # Ensure the database and registered S3 location exist first.
  depends_on = [
    aws_glue_catalog_database.curated,
    aws_lakeformation_resource.curated
  ]
}

# Allow the metrics Lambda to query all columns except patient_hash.
resource "aws_lakeformation_permissions" "metrics_columns" {
  principal   = aws_iam_role.metrics_api.arn
  permissions = ["SELECT"]

  table_with_columns {
    database_name         = aws_glue_catalog_database.curated.name
    name                  = aws_glue_catalog_table.patient_visits.name
    catalog_id            = data.aws_caller_identity.current.account_id
    wildcard              = true
    excluded_column_names = ["patient_hash"]
  }

  # Grant database discovery before granting column-level access.
  depends_on = [
    aws_lakeformation_permissions.metrics_database
  ]
}

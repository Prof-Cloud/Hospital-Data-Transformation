
# Catalog database that holds the table definition.
# Underscores are used because Athena does not accept dashes in database names.
resource "aws_glue_catalog_database" "curated" {
  name = "${replace(local.name_prefix, "-", "_")}_curated"
}

# Describes the JSON files in the curated bucket as a table.
# Partition projection lets Athena find new days without any crawler.
resource "aws_glue_catalog_table" "patient_visits" {
  name          = "patient_visits"
  database_name = aws_glue_catalog_database.curated.name
  table_type    = "EXTERNAL_TABLE"

  # Ensure Lake Formation grants CREATE_TABLE before creating the Glue table.
  depends_on = [
    aws_lakeformation_data_lake_settings.main
  ]

  parameters = {
    "classification"                = "json"
    "projection.enabled"            = "true"
    "projection.ingest_date.type"   = "date"
    "projection.ingest_date.format" = "yyyy-MM-dd"
    "projection.ingest_date.range"  = "2026-01-01,NOW"
    "storage.location.template"     = "s3://${aws_s3_bucket.curated.bucket}/patient_visits/ingest_date=$${ingest_date}/"
  }

  partition_keys {
    name = "ingest_date"
    type = "string"
  }

  storage_descriptor {
    location      = "s3://${aws_s3_bucket.curated.bucket}/patient_visits/"
    input_format  = "org.apache.hadoop.mapred.TextInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat"

    ser_de_info {
      serialization_library = "org.openx.data.jsonserde.JsonSerDe"
    }

    columns {
      name = "patient_hash"
      type = "string"
    }

    columns {
      name = "visit_id"
      type = "string"
    }

    columns {
      name = "facility_code"
      type = "string"
    }

    columns {
      name = "admit_date"
      type = "date"
    }

    columns {
      name = "discharge_date"
      type = "date"
    }

    columns {
      name = "diagnosis_code"
      type = "string"
    }

    columns {
      name = "patient_class"
      type = "string"
    }
  }
}

# Used by the Lake Formation script and the test commands.
output "curated_database_name" {
  value = aws_glue_catalog_database.curated.name
}

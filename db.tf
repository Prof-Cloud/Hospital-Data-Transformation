# Tracks every message and its status, for example RECEIVED, PARSED or FAILED.
# There is no expiry setting, so records are never deleted.
resource "aws_dynamodb_table" "messages" {
  name         = "${local.name_prefix}-messages"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "message_id"

  attribute {
    name = "message_id"
    type = "S"
  }

  # Point-in-time recovery lets us restore the table to any second in the last 35 days.
  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.main.arn
  }

  # DEV/DEMO ONLY: Turned off so Terraform can destroy the table when the project ends.
  # PRODUCTION: Set deletion_protection_enabled = true so the table cannot be deleted by accident.
  deletion_protection_enabled = false
}

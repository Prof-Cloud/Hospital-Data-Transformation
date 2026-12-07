# One encryption key used by the buckets and the table. AWS rotates it every year.
resource "aws_kms_key" "main" {
  description             = "${local.name_prefix} data encryption key"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.name_prefix}"
  target_key_id = aws_kms_key.main.key_id
}

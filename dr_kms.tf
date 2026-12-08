# Encryption key for the backup region. Keys cannot be shared between regions, so the backup region needs its own.
resource "aws_kms_key" "dr" {
  provider                = aws.dr
  description             = "${local.name_prefix} backup region encryption key"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}

resource "aws_kms_alias" "dr" {
  provider      = aws.dr
  name          = "alias/${local.name_prefix}-dr"
  target_key_id = aws_kms_key.dr.key_id
}

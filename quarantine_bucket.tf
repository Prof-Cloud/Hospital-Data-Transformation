
# QUARANTINE BUCKET
# Holds copies of messages that could not be processed.
# This allows failed messages to be reviewed and reprocessed.

# DEV/DEMO ONLY: Allows Terraform to empty and destroy this bucket.
# PRODUCTION: Set force_destroy = false and follow the organization's data-retention policy.
resource "aws_s3_bucket" "quarantine" {
  bucket        = "${local.name_prefix}-quarantine"
  force_destroy = true
}

# Enable versioning to preserve object history.
resource "aws_s3_bucket_versioning" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt quarantine data using the primary KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
  }
}

# Block all public access.
resource "aws_s3_bucket_public_access_block" "quarantine" {
  bucket                  = aws_s3_bucket.quarantine.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Old quarantine files move to cheaper Glacier storage.
resource "aws_s3_bucket_lifecycle_configuration" "quarantine" {
  bucket = aws_s3_bucket.quarantine.id

  rule {
    id     = "archive-only"
    status = "Enabled"

    filter {}

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    transition {
      days          = 365
      storage_class = "GLACIER"
    }
  }

  depends_on = [aws_s3_bucket_versioning.quarantine]
}

# Where failed messages are copied.
output "quarantine_bucket_name" {
  value = aws_s3_bucket.quarantine.bucket
}

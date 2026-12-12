
# DISASTER RECOVERY S3 BUCKETS
# These buckets are created in the secondary AWS region.
# They receive replicated copies of the primary S3 buckets.


# DR RAW BUCKET
# Receives replicated copies of the primary raw bucket.
# DEV/DEMO ONLY: Allows Terraform to empty and destroy this bucket.
# PRODUCTION: Set force_destroy = false and follow the DR data-retention process.

resource "aws_s3_bucket" "raw_dr" {
  provider = aws.dr

  bucket = "${var.raw_bucket_name}-dr"

  # Object Lock must also be enabled on the destination bucket to replicate
  # object versions that carry retention settings or legal holds.
  object_lock_enabled = true

  # DEV/DEMO ONLY: Allows Terraform to empty and destroy the DR bucket when
  # no active object retention period or legal hold prevents deletion.
  force_destroy = true
}

# Enable versioning for S3 replication.
resource "aws_s3_bucket_versioning" "raw_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.raw_dr.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt the DR raw bucket using the DR KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "raw_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.raw_dr.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.dr.arn
    }
  }
}

# Block all public access.
resource "aws_s3_bucket_public_access_block" "raw_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.raw_dr.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}


# DR CURATED BUCKET
# DEV/DEMO ONLY: Allows Terraform to empty and destroy this bucket.
# PRODUCTION: Set force_destroy = false and follow the DR data-retention process.

resource "aws_s3_bucket" "curated_dr" {
  provider      = aws.dr
  bucket        = "${var.curated_bucket_name}-dr"
  force_destroy = true
}

# Enable versioning for S3 replication.
resource "aws_s3_bucket_versioning" "curated_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.curated_dr.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt the DR curated bucket using the DR KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "curated_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.curated_dr.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.dr.arn
    }
  }
}

# Block all public access.
resource "aws_s3_bucket_public_access_block" "curated_dr" {
  provider = aws.dr
  bucket   = aws_s3_bucket.curated_dr.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

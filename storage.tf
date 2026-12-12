# Raw bucket
# Holds the original files exactly as they arrived. Object Lock capability remains enabled.
# DEV/DEMO ONLY: Allows Terraform to delete all object versions when destroying the bucket,
# provided no object-level retention period or legal hold is still active.
# PRODUCTION: Set force_destroy = false and follow the organization's data-retention process.
resource "aws_s3_bucket" "raw" {
  bucket              = var.raw_bucket_name
  object_lock_enabled = true
  force_destroy       = true
}

# Versioning keeps every old copy of a file.
resource "aws_s3_bucket_versioning" "raw" {
  bucket = aws_s3_bucket.raw.id

  versioning_configuration {
    status = "Enabled"
  }
}

# OPTIONAL DEFAULT RETENTION — intentionally disabled for this project/demo.
# The bucket still has Object Lock ENABLED above, so individual objects can receive
# retention settings or legal holds when the application/workflow explicitly applies them.
#
# Uncomment this resource only when you intentionally want every newly written object
# to receive default GOVERNANCE retention. While an object's retention or legal hold is
# active, force_destroy = true cannot simply bypass it; bucket teardown may be blocked
# until retention expires or an authorized workflow explicitly removes/bypasses it.
#
# resource "aws_s3_bucket_object_lock_configuration" "raw" {
#   bucket = aws_s3_bucket.raw.id
#
#   rule {
#     default_retention {
#       mode = "GOVERNANCE"
#       days = var.object_lock_days
#     }
#   }
#
#   depends_on = [aws_s3_bucket_versioning.raw]
# }

resource "aws_s3_bucket_server_side_encryption_configuration" "raw" {
  bucket = aws_s3_bucket.raw.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "raw" {
  bucket                  = aws_s3_bucket.raw.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Old files move to cheaper Glacier storage. Nothing is ever deleted.
resource "aws_s3_bucket_lifecycle_configuration" "raw" {
  bucket = aws_s3_bucket.raw.id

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

    transition {
      days          = 730
      storage_class = "DEEP_ARCHIVE"
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER_IR"
    }
  }

  depends_on = [aws_s3_bucket_versioning.raw]
}

# Curated bucket
# DEV/DEMO ONLY: Allows Terraform to empty and destroy this bucket.
# PRODUCTION: Set force_destroy = false to prevent accidental data deletion.
resource "aws_s3_bucket" "curated" {
  bucket        = var.curated_bucket_name
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "curated" {
  bucket = aws_s3_bucket.curated.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "curated" {
  bucket = aws_s3_bucket.curated.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main.arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "curated" {
  bucket                  = aws_s3_bucket.curated.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "curated" {
  bucket = aws_s3_bucket.curated.id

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

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER_IR"
    }
  }

  depends_on = [aws_s3_bucket_versioning.curated]
}
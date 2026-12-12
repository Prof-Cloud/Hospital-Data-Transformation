# S3 CROSS-REGION REPLICATION
# Copies objects from the primary region to the DR region.
# Object versions are replicated; delete markers are disabled.

# REPLICATION IAM ROLE

resource "aws_iam_role" "replication" {
  name = "${local.name_prefix}-replication"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = "sts:AssumeRole"

        Principal = {
          Service = "s3.amazonaws.com"
        }
      }
    ]
  })
}


# REPLICATION IAM POLICY

resource "aws_iam_role_policy" "replication" {
  name = "${local.name_prefix}-replication"
  role = aws_iam_role.replication.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [

      # Read replication configuration from source buckets.
      {
        Effect = "Allow"

        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]

        Resource = [
          aws_s3_bucket.raw.arn,
          aws_s3_bucket.curated.arn
        ]
      },

      # Read source object versions.
      {
        Effect = "Allow"

        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging",
          # Required to read Object Lock metadata so it can be replicated with the object.
          "s3:GetObjectRetention",
          "s3:GetObjectLegalHold"
        ]

        Resource = [
          "${aws_s3_bucket.raw.arn}/*",
          "${aws_s3_bucket.curated.arn}/*"
        ]
      },

      # Write replicated objects to DR buckets.
      {
        Effect = "Allow"

        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]

        Resource = [
          "${aws_s3_bucket.raw_dr.arn}/*",
          "${aws_s3_bucket.curated_dr.arn}/*"
        ]
      },

      # Decrypt source objects using the primary KMS key.
      {
        Effect = "Allow"

        Action = [
          "kms:Decrypt"
        ]

        Resource = aws_kms_key.main.arn
      },

      # Encrypt replicated objects using the DR KMS key.
      {
        Effect = "Allow"

        Action = [
          "kms:Encrypt",
          "kms:GenerateDataKey"
        ]

        Resource = aws_kms_key.dr.arn
      }
    ]
  })
}


# RAW BUCKET REPLICATION

resource "aws_s3_bucket_replication_configuration" "raw" {
  bucket = aws_s3_bucket.raw.id
  role   = aws_iam_role.replication.arn

  rule {
    id     = "copy-raw-to-backup"
    status = "Enabled"

    filter {}

    delete_marker_replication {
      status = "Disabled"
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }

    destination {
      bucket = aws_s3_bucket.raw_dr.arn

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.dr.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.raw,
    aws_s3_bucket_versioning.raw_dr,
    aws_s3_bucket.raw_dr,
    aws_iam_role_policy.replication,
    aws_s3_bucket_server_side_encryption_configuration.raw_dr
  ]
}


# CURATED BUCKET REPLICATION

resource "aws_s3_bucket_replication_configuration" "curated" {
  bucket = aws_s3_bucket.curated.id
  role   = aws_iam_role.replication.arn

  rule {
    id     = "copy-curated-to-backup"
    status = "Enabled"

    filter {}

    delete_marker_replication {
      status = "Disabled"
    }

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }

    destination {
      bucket = aws_s3_bucket.curated_dr.arn

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.dr.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.curated,
    aws_s3_bucket_versioning.curated_dr,
    aws_iam_role_policy.replication,
    aws_s3_bucket_server_side_encryption_configuration.curated_dr
  ]
}

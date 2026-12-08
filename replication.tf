# Role that lets S3 copy files from the main buckets to the backup buckets.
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

# The role can read the main buckets, write the backup buckets and use both encryption keys.
resource "aws_iam_role_policy" "replication" {
  name = "${local.name_prefix}-replication"
  role = aws_iam_role.replication.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetReplicationConfiguration", "s3:ListBucket"]
        Resource = [
          aws_s3_bucket.raw.arn,
          aws_s3_bucket.curated.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Resource = [
          "${aws_s3_bucket.raw.arn}/*",
          "${aws_s3_bucket.curated.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = ["s3:ReplicateObject", "s3:ReplicateDelete", "s3:ReplicateTags"]
        Resource = [
          "arn:aws:s3:::${var.raw_bucket_name}-dr/*",
          "arn:aws:s3:::${var.curated_bucket_name}-dr/*"
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = aws_kms_key.main.arn
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Encrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.dr.arn
      }
    ]
  })
}

# Copies new raw files to the backup region. Deletes are never copied, so nothing is lost.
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
      bucket = "arn:aws:s3:::${var.raw_bucket_name}-dr"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.dr.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.raw,
    aws_iam_role_policy.replication
  ]
}

# Same copy rule for the curated bucket.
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
      bucket = "arn:aws:s3:::${var.curated_bucket_name}-dr"

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.dr.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.curated,
    aws_iam_role_policy.replication
  ]
}
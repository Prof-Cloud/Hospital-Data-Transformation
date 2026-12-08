# Turns on Macie, which finds personal information stored in S3.
resource "aws_macie2_account" "main" {}

# Scans the curated bucket once a day. Any finding means de-identification missed something.
resource "aws_macie2_classification_job" "curated_scan" {
  name     = "${local.name_prefix}-curated-scan"
  job_type = "SCHEDULED"

  schedule_frequency {
    daily_schedule = true
  }

  s3_job_definition {
    bucket_definitions {
      account_id = data.aws_caller_identity.current.account_id
      buckets    = [aws_s3_bucket.curated.bucket]
    }
  }

  depends_on = [aws_macie2_account.main]
}

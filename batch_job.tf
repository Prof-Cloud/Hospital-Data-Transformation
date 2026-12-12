# Uploads the job script to the scripts bucket.
resource "aws_s3_object" "batch_script" {
  bucket                 = aws_s3_bucket.scripts.id
  key                    = "glue/batch_encounters.py"
  source                 = "${path.module}/glue/batch_encounters.py"
  source_hash            = filemd5("${path.module}/glue/batch_encounters.py")
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.main.arn
}

# Encrypts the job's logs and temporary files with our key.
resource "aws_glue_security_configuration" "main" {
  name = "${local.name_prefix}-glue"

  encryption_configuration {
    cloudwatch_encryption {
      cloudwatch_encryption_mode = "SSE-KMS"
      kms_key_arn                = aws_kms_key.main.arn
    }

    job_bookmarks_encryption {
      job_bookmarks_encryption_mode = "CSE-KMS"
      kms_key_arn                   = aws_kms_key.main.arn
    }

    s3_encryption {
      s3_encryption_mode = "SSE-KMS"
      kms_key_arn        = aws_kms_key.main.arn
    }
  }
}

# Turns Synthea encounter files into de-identified records. Bookmarks make it skip files it has already read.
resource "aws_glue_job" "batch_encounters" {
  name                   = "${local.name_prefix}-batch-encounters"
  role_arn               = aws_iam_role.glue.arn
  glue_version           = "4.0"
  worker_type            = "G.1X"
  number_of_workers      = 2
  timeout                = 30
  security_configuration = aws_glue_security_configuration.main.name
  connections            = [aws_glue_connection.network.name]

  command {
    name            = "glueetl"
    script_location = "s3://${aws_s3_bucket.scripts.bucket}/${aws_s3_object.batch_script.key}"
    python_version  = "3"
  }

  default_arguments = {
    "--job-bookmark-option" = "job-bookmark-enable"
    "--TempDir"             = "s3://${aws_s3_bucket.scripts.bucket}/tmp/"
    "--raw_bucket"          = aws_s3_bucket.raw.bucket
    "--curated_bucket"      = aws_s3_bucket.curated.bucket
    "--salt_secret_id"      = aws_secretsmanager_secret.hash_salt_1.name
  }

  depends_on = [aws_vpc_endpoint.glue]
}

# The daily schedule (06:00 UTC) is switched off for this project, so the job only runs when you start it by hand.
# PRODUCTION: Set enabled = true to run it every day.
resource "aws_glue_trigger" "batch_daily" {
  name     = "${local.name_prefix}-batch-daily"
  type     = "SCHEDULED"
  schedule = "cron(0 6 * * ? *)"
  enabled  = false

  actions {
    job_name = aws_glue_job.batch_encounters.name
  }
}

# Name of the job, for the start command in README_part5.md.
output "batch_job_name" {
  value = aws_glue_job.batch_encounters.name
}

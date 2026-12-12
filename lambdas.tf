# Packs the src folder into one zip. Both functions use the same zip with different entry points.
data "archive_file" "lambdas" {
  type        = "zip"
  source_dir  = "${path.module}/src"
  output_path = "${path.module}/lambda.zip"
  excludes    = ["__pycache__"]
}

# Logs are kept forever. The functions never write message content to them.
resource "aws_cloudwatch_log_group" "parse_hl7" {
  name = "/aws/lambda/${local.name_prefix}-parse-hl7"
}

resource "aws_cloudwatch_log_group" "deidentify" {
  name = "/aws/lambda/${local.name_prefix}-deidentify"
}

# Reads one HL7 message and turns it into JSON.
resource "aws_lambda_function" "parse_hl7" {
  function_name    = "${local.name_prefix}-parse-hl7"
  role             = aws_iam_role.parse.arn
  runtime          = "python3.12"
  handler          = "parse_hl7.lambda_handler"
  filename         = data.archive_file.lambdas.output_path
  source_code_hash = data.archive_file.lambdas.output_base64sha256
  timeout          = 30
  memory_size      = 256

  environment {
    variables = {
      TABLE_NAME        = aws_dynamodb_table.messages.name
      QUARANTINE_BUCKET = aws_s3_bucket.quarantine.bucket
    }
  }

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.workloads.id]
  }

  depends_on = [aws_cloudwatch_log_group.parse_hl7, aws_iam_role_policy_attachment.parse_network]
}

# Removes identifying information and writes the safe record to the curated bucket.
resource "aws_lambda_function" "deidentify" {
  function_name    = "${local.name_prefix}-deidentify"
  role             = aws_iam_role.deidentify.arn
  runtime          = "python3.12"
  handler          = "deidentify.lambda_handler"
  filename         = data.archive_file.lambdas.output_path
  source_code_hash = data.archive_file.lambdas.output_base64sha256
  timeout          = 30
  memory_size      = 256

  environment {
    variables = {
      CURATED_BUCKET = aws_s3_bucket.curated.bucket
      SALT_SECRET_ID = aws_secretsmanager_secret.hash_salt_1.name
    }
  }

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.workloads.id]
  }

  depends_on = [aws_cloudwatch_log_group.deidentify, aws_iam_role_policy_attachment.deidentify_network]
}

# Role for the function that answers API requests. It may run queries and read results, and nothing else.
resource "aws_iam_role" "metrics_api" {
  name = "${local.name_prefix}-metrics-api"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "metrics_api_network" {
  role       = aws_iam_role.metrics_api.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "metrics_api" {
  name = "${local.name_prefix}-metrics-api"
  role = aws_iam_role.metrics_api.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["athena:StartQueryExecution", "athena:GetQueryExecution", "athena:GetQueryResults"]
        Resource = aws_athena_workgroup.main.arn
      },
      {
        Effect = "Allow"
        Action = ["glue:GetDatabase", "glue:GetTable", "glue:GetPartitions"]
        Resource = [
          "arn:aws:glue:${var.region}:${data.aws_caller_identity.current.account_id}:catalog",
          aws_glue_catalog_database.curated.arn,
          aws_glue_catalog_table.patient_visits.arn
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["lakeformation:GetDataAccess"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:ListBucket", "s3:GetBucketLocation"]
        Resource = [aws_s3_bucket.athena_results.arn, "${aws_s3_bucket.athena_results.arn}/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.main.arn
      }
    ]
  })
}

# Logs are kept forever. The function never writes query results to them.
resource "aws_cloudwatch_log_group" "metrics_api" {
  name = "/aws/lambda/${local.name_prefix}-metrics-api"
}

# Runs the metrics query and returns the answer as JSON. It reuses the zip built in Part 5.
resource "aws_lambda_function" "metrics_api" {
  function_name    = "${local.name_prefix}-metrics-api"
  role             = aws_iam_role.metrics_api.arn
  runtime          = "python3.12"
  handler          = "metrics_api.lambda_handler"
  filename         = data.archive_file.lambdas.output_path
  source_code_hash = data.archive_file.lambdas.output_base64sha256
  timeout          = 40
  memory_size      = 256

  environment {
    variables = {
      WORKGROUP = aws_athena_workgroup.main.name
      DATABASE  = aws_glue_catalog_database.curated.name
    }
  }

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.workloads.id]
  }

  depends_on = [aws_cloudwatch_log_group.metrics_api, aws_iam_role_policy_attachment.metrics_api_network]
}

# Sends an email if the function fails.
resource "aws_cloudwatch_metric_alarm" "metrics_api_errors" {
  alarm_name          = "${local.name_prefix}-metrics-api-errors"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = aws_lambda_function.metrics_api.function_name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

# Name of the function, for the test command in README_part6.md.
output "metrics_function_name" {
  value = aws_lambda_function.metrics_api.function_name
}

# The workflow for one HL7 message. Admit messages are de-identified, other message types are skipped, and any error marks the message as FAILED.
resource "aws_sfn_state_machine" "pipeline" {
  name     = "${local.name_prefix}-pipeline"
  role_arn = aws_iam_role.pipeline.arn

  definition = jsonencode({
    Comment = "Parse an HL7 message, remove identifying data, record the result"
    StartAt = "ParseHL7"
    States = {
      ParseHL7 = {
        Type       = "Task"
        Resource   = aws_lambda_function.parse_hl7.arn
        ResultPath = "$.parse"
        Retry = [
          {
            ErrorEquals     = ["Lambda.ServiceException", "Lambda.TooManyRequestsException"]
            IntervalSeconds = 2
            MaxAttempts     = 3
            BackoffRate     = 2
          }
        ]
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            ResultPath  = "$.error"
            Next        = "MarkFailed"
          }
        ]
        Next = "IsAdmission"
      }

      IsAdmission = {
        Type = "Choice"
        Choices = [
          {
            Variable      = "$.parse.message_type"
            StringMatches = "ADT*"
            Next          = "Deidentify"
          }
        ]
        Default = "MarkSkipped"
      }

      Deidentify = {
        Type       = "Task"
        Resource   = aws_lambda_function.deidentify.arn
        ResultPath = "$.deidentify"
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            ResultPath  = "$.error"
            Next        = "MarkFailed"
          }
        ]
        Next = "MarkPublished"
      }

      MarkPublished = {
        Type     = "Task"
        Resource = "arn:aws:states:::dynamodb:updateItem"
        Parameters = {
          TableName                = aws_dynamodb_table.messages.name
          Key                      = { "message_id" = { "S.$" = "$.message_id" } }
          UpdateExpression         = "SET #s = :s, updated_at = :t"
          ExpressionAttributeNames = { "#s" = "status" }
          ExpressionAttributeValues = {
            ":s" = { "S" = "PUBLISHED" }
            ":t" = { "S.$" = "$$.State.EnteredTime" }
          }
        }
        End = true
      }

      MarkSkipped = {
        Type     = "Task"
        Resource = "arn:aws:states:::dynamodb:updateItem"
        Parameters = {
          TableName                = aws_dynamodb_table.messages.name
          Key                      = { "message_id" = { "S.$" = "$.message_id" } }
          UpdateExpression         = "SET #s = :s, updated_at = :t"
          ExpressionAttributeNames = { "#s" = "status" }
          ExpressionAttributeValues = {
            ":s" = { "S" = "SKIPPED" }
            ":t" = { "S.$" = "$$.State.EnteredTime" }
          }
        }
        End = true
      }

      MarkFailed = {
        Type     = "Task"
        Resource = "arn:aws:states:::dynamodb:updateItem"
        Parameters = {
          TableName                = aws_dynamodb_table.messages.name
          Key                      = { "message_id" = { "S.$" = "$.message_id" } }
          UpdateExpression         = "SET #s = :s, updated_at = :t"
          ExpressionAttributeNames = { "#s" = "status" }
          ExpressionAttributeValues = {
            ":s" = { "S" = "FAILED" }
            ":t" = { "S.$" = "$$.State.EnteredTime" }
          }
        }
        Next = "Failed"
      }

      Failed = {
        Type = "Fail"
      }
    }
  })
}

# Makes the raw bucket announce new files to EventBridge.
resource "aws_s3_bucket_notification" "raw" {
  bucket      = aws_s3_bucket.raw.id
  eventbridge = true
}

# Fires when the listener saves a new message under hl7/.
resource "aws_cloudwatch_event_rule" "new_hl7_message" {
  name = "${local.name_prefix}-new-hl7-message"

  event_pattern = jsonencode({
    source        = ["aws.s3"]
    "detail-type" = ["Object Created"]
    detail = {
      bucket = {
        name = [aws_s3_bucket.raw.bucket]
      }
      object = {
        key = [{ prefix = "hl7/" }]
      }
    }
  })
}

# Starts the workflow and hands it the bucket and file name.
resource "aws_cloudwatch_event_target" "new_hl7_message" {
  rule     = aws_cloudwatch_event_rule.new_hl7_message.name
  arn      = aws_sfn_state_machine.pipeline.arn
  role_arn = aws_iam_role.start_pipeline.arn

  input_transformer {
    input_paths = {
      bucket = "$.detail.bucket.name"
      key    = "$.detail.object.key"
    }
    input_template = "{\"message_id\": <key>, \"bucket\": <bucket>, \"key\": <key>}"
  }

  depends_on = [aws_iam_role_policy.start_pipeline]
}

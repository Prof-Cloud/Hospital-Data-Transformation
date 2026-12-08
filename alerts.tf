# Topic that sends alert emails. The alerts hold no patient data, so it is not encrypted with our key.
resource "aws_sns_topic" "alerts" {
  name = "${local.name_prefix}-alerts"
}

# You must click the confirmation link in the first email AWS sends to this address.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# Lets the event rules below publish to the topic.
resource "aws_sns_topic_policy" "alerts" {
  arn = aws_sns_topic.alerts.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sns:Publish"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Resource = aws_sns_topic.alerts.arn
      }
    ]
  })
}

# ---------- Macie ----------
# Sends an email if Macie finds personal information in the curated bucket.
resource "aws_cloudwatch_event_rule" "macie_finding" {
  name = "${local.name_prefix}-macie-finding"

  event_pattern = jsonencode({
    source        = ["aws.macie"]
    "detail-type" = ["Macie Finding"]
  })
}

resource "aws_cloudwatch_event_target" "macie_finding" {
  rule = aws_cloudwatch_event_rule.macie_finding.name
  arn  = aws_sns_topic.alerts.arn
}

# ---------- GuardDuty ----------
# Sends an email when GuardDuty detects suspicious activity.
resource "aws_cloudwatch_event_rule" "guardduty_finding" {
  name = "${local.name_prefix}-guardduty-finding"

  event_pattern = jsonencode({
    source        = ["aws.guardduty"]
    "detail-type" = ["GuardDuty Finding"]
  })
}

resource "aws_cloudwatch_event_target" "guardduty_finding" {
  rule = aws_cloudwatch_event_rule.guardduty_finding.name
  arn  = aws_sns_topic.alerts.arn
}

# ---------- Backup ----------
# Sends an email when a backup job fails.
resource "aws_cloudwatch_event_rule" "backup_failed" {
  name = "${local.name_prefix}-backup-failed"

  event_pattern = jsonencode({
    source        = ["aws.backup"]
    "detail-type" = ["Backup Job State Change"]
    detail = {
      state = ["FAILED"]
    }
  })
}

resource "aws_cloudwatch_event_target" "backup_failed" {
  rule = aws_cloudwatch_event_rule.backup_failed.name
  arn  = aws_sns_topic.alerts.arn
}

# Later parts read this value.
output "alerts_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

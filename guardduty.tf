# Watches the account for suspicious activity such as stolen credentials.
resource "aws_guardduty_detector" "main" {
  enable = true
}

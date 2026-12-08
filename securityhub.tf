# Collects security findings from all services into one place.
resource "aws_securityhub_account" "main" {}

# Checks the account against AWS's own recommended security settings.
resource "aws_securityhub_standards_subscription" "aws_best_practices" {
  standards_arn = "arn:aws:securityhub:${var.region}::standards/aws-foundational-security-best-practices/v/1.0.0"

  depends_on = [aws_securityhub_account.main]
}

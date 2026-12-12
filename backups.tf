# Vault that stores the daily DynamoDB backups in the main region.
# DEV/DEMO ONLY: force_destroy lets Terraform delete the vault together with its backups.
# PRODUCTION: Set force_destroy = false.
resource "aws_backup_vault" "main" {
  name          = "${local.name_prefix}-vault"
  kms_key_arn   = aws_kms_key.main.arn
  force_destroy = true
}

# Backups cannot be deleted for at least 7 days. This protects them from mistakes.
resource "aws_backup_vault_lock_configuration" "main" {
  backup_vault_name  = aws_backup_vault.main.name
  min_retention_days = 7
}

# Vault in the backup region that receives a copy of every backup.
# DEV/DEMO ONLY: force_destroy lets Terraform delete the vault together with its backups.
# PRODUCTION: Set force_destroy = false.
resource "aws_backup_vault" "dr" {
  provider      = aws.dr
  name          = "${local.name_prefix}-vault-dr"
  kms_key_arn   = aws_kms_key.dr.arn
  force_destroy = true
}

# Role that lets AWS Backup read the table and write to the vaults.
resource "aws_iam_role" "backup" {
  name = "${local.name_prefix}-backup"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "backup.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "backup_restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

# The backup role needs the encryption keys to read the table and write encrypted backups.
resource "aws_iam_role_policy" "backup_keys" {
  name = "${local.name_prefix}-backup-keys"
  role = aws_iam_role.backup.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:CreateGrant",
          "kms:DescribeKey"
        ]
        Resource = [
          aws_kms_key.main.arn,
          aws_kms_key.dr.arn
        ]
      }
    ]
  })
}

# Runs every day at 05:00 UTC and copies each backup to the backup region. No delete setting means backups are kept forever.
resource "aws_backup_plan" "daily" {
  name = "${local.name_prefix}-daily"

  rule {
    rule_name         = "daily-backup-with-copy"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 5 * * ? *)"

    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn
    }
  }
}

# Chooses what to back up, which is the message table.
resource "aws_backup_selection" "messages_table" {
  name         = "${local.name_prefix}-messages-table"
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn

  resources = [aws_dynamodb_table.messages.arn]
}

# Generates a short random suffix so repeated destroy/recreate runs do not collide
# with a secret name still sitting in AWS Secrets Manager's pending-deletion queue.
resource "random_id" "hash_salt_suffix" {
  byte_length = 3
}

# Secret value mixed into every hash, so hashes cannot be guessed from the original IDs.
# Terraform creates the empty secret. You add the value once with the command in README_part5.md, so it never appears in Terraform state.
resource "aws_secretsmanager_secret" "hash_salt_1" {
  # Appends a random hex suffix (for example, hash-salt1-a1b2c3) to prevent name conflicts on recreate.
  name       = "${local.name_prefix}/hash-salt1-${random_id.hash_salt_suffix.hex}"
  kms_key_id = aws_kms_key.main.arn

  # DEV/DEMO ONLY: Deletes the secret immediately on destroy.
  # PRODUCTION: Remove this line so deleted secrets have a recovery window.
  recovery_window_in_days = 0
}

output "hash_salt_secret_name" {
  value = aws_secretsmanager_secret.hash_salt_1.name
}
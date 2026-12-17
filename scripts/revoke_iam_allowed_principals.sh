#!/usr/bin/env bash
# Lake Formation only enforces column rules after the default open access is removed. Run this once after the first apply.
# Run it from the folder with the Terraform files so it can read the database name.
set -uo pipefail

DB="$(terraform output -raw curated_database_name)"
OPEN='DataLakePrincipalIdentifier=IAM_ALLOWED_PRINCIPALS'
status=0

# Removes the open access from one resource. If it is already gone, that counts as success.
revoke() {
  local label="$1"
  local resource="$2"
  local output
  if output=$(aws lakeformation revoke-permissions --principal "$OPEN" --permissions ALL --resource "$resource" 2>&1); then
    echo "Removed open access from the $label."
  elif echo "$output" | grep -q "does not have"; then
    echo "The $label already has no open access. Nothing to do."
  else
    echo "$output" >&2
    status=1
  fi
}

revoke "table" "{\"Table\":{\"DatabaseName\":\"$DB\",\"Name\":\"patient_visits\"}}"
revoke "database" "{\"Database\":{\"Name\":\"$DB\"}}"

if [ "$status" -eq 0 ]; then
  echo "Done. Column rules now apply to $DB."
fi
exit "$status"
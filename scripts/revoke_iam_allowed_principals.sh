#!/usr/bin/env bash
# Lake Formation only enforces column rules after the default open access is removed. Run this once after the first apply.
# Run it from the folder with the Terraform files so it can read the database name.
set -euo pipefail

DB="$(terraform output -raw curated_database_name)"
OPEN='DataLakePrincipalIdentifier=IAM_ALLOWED_PRINCIPALS'

aws lakeformation revoke-permissions --principal "$OPEN" --permissions ALL \
  --resource "{\"Table\":{\"DatabaseName\":\"$DB\",\"Name\":\"patient_visits\"}}"
aws lakeformation revoke-permissions --principal "$OPEN" --permissions ALL \
  --resource "{\"Database\":{\"Name\":\"$DB\"}}"
echo "Open access removed from $DB."

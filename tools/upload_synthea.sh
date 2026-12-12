#!/usr/bin/env bash
# Uploads the encounters file from a Synthea CSV folder to the raw bucket under batch/encounters/.
# Run it from the folder with the Terraform files so it can read the bucket name.
set -euo pipefail

FOLDER="${1:?usage: upload_synthea.sh <synthea csv folder>}"
BUCKET="$(terraform output -raw raw_bucket_name)"

if [ ! -f "$FOLDER/encounters.csv" ]; then
  echo "encounters.csv was not found in $FOLDER" >&2
  exit 1
fi

aws s3 cp "$FOLDER/encounters.csv" "s3://$BUCKET/batch/encounters/encounters-$(date +%Y%m%d%H%M%S).csv"

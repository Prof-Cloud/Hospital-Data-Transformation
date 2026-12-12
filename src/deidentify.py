"""Removes identifying information from a parsed message and saves the result to the curated bucket.
Names, birth dates, addresses and free text are dropped. Patient and visit IDs are replaced by salted hashes.
"""
import hashlib
import json
import os
import re
from datetime import datetime, timezone

_salt_cache = {}


def hash_value(salt, value):
    """One-way hash. The same input always gives the same output, but it cannot be reversed."""
    if not value:
        return None
    return hashlib.sha256((salt + value).encode("utf-8")).hexdigest()


def to_date(timestamp):
    """Turns 20270104103000 into 2027-01-04. Returns None if there is no date."""
    digits = re.sub(r"\D", "", timestamp or "")[:8]
    if len(digits) < 8:
        return None
    return f"{digits[:4]}-{digits[4:6]}-{digits[6:8]}"


def build_curated_record(parsed, salt):
    """Keeps only the fields that are safe to analyse."""
    if not parsed.get("patient_id"):
        raise ValueError("Message has no patient ID")
    return {
        "patient_hash": hash_value(salt, parsed["patient_id"]),
        "visit_id": hash_value(salt, parsed.get("visit_id")),
        "facility_code": parsed.get("facility_code"),
        "admit_date": to_date(parsed.get("admit_ts")),
        "discharge_date": to_date(parsed.get("discharge_ts")),
        "diagnosis_code": parsed.get("diagnosis_code"),
        "patient_class": parsed.get("patient_class"),
    }


def get_salt():
    if "salt" not in _salt_cache:
        import boto3

        client = boto3.client("secretsmanager")
        _salt_cache["salt"] = client.get_secret_value(SecretId=os.environ["SALT_SECRET_ID"])["SecretString"]
    return _salt_cache["salt"]


def lambda_handler(event, context):
    import boto3

    s3 = boto3.client("s3")
    parsed_key = event["parse"]["parsed_key"]
    body = s3.get_object(Bucket=event["bucket"], Key=parsed_key)["Body"].read()
    parsed = json.loads(body)

    record = build_curated_record(parsed, get_salt())
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    curated_key = f"patient_visits/ingest_date={today}/{parsed['message_id']}.json"
    s3.put_object(
        Bucket=os.environ["CURATED_BUCKET"],
        Key=curated_key,
        Body=(json.dumps(record, separators=(",", ":")) + "\n").encode("utf-8"),
    )
    return {"curated_key": curated_key}

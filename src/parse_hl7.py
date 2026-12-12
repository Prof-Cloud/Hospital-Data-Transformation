"""Parses one HL7 v2 message from the raw bucket into JSON.
Step Functions sends {"message_id", "bucket", "key"}. On failure the message is copied to the quarantine bucket and the error is raised.
"""
import json
import os
import re
from datetime import datetime, timezone


def _get(fields, index):
    return fields[index] if len(fields) > index else ""


def _component(value, index=0):
    parts = value.split("^")
    return parts[index] if len(parts) > index else ""


def parse_hl7(message):
    """Turns the text of an HL7 v2 message into a dictionary."""
    segments = [s for s in re.split(r"[\r\n]+", message.strip()) if s]
    if not segments or not segments[0].startswith("MSH|"):
        raise ValueError("Message does not start with an MSH segment")

    # MSH-1 is the separator itself, so MSH-n is at position n-1 in this list.
    msh = segments[0].split("|")
    by_name = {}
    for segment in segments[1:]:
        fields = segment.split("|")
        by_name.setdefault(fields[0], fields)

    pid = by_name.get("PID", [])
    pv1 = by_name.get("PV1", [])
    dg1 = by_name.get("DG1", [])

    message_id = re.sub(r"[^A-Za-z0-9_-]", "", _get(msh, 9))
    if not message_id:
        raise ValueError("Missing message ID in MSH-10")

    return {
        "message_id": message_id,
        "message_type": _get(msh, 8),
        "facility_code": _component(_get(msh, 3)),
        "patient_id": _component(_get(pid, 3)),
        "patient_name": _get(pid, 5),
        "dob": _get(pid, 7),
        "address": _get(pid, 11),
        "patient_class": _get(pv1, 2),
        "visit_id": _component(_get(pv1, 19)),
        "admit_ts": _get(pv1, 44),
        "discharge_ts": _get(pv1, 45),
        "diagnosis_code": _component(_get(dg1, 3)),
    }


def lambda_handler(event, context):
    import boto3

    s3 = boto3.client("s3")
    table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
    bucket, key, message_id = event["bucket"], event["key"], event["message_id"]

    def track(status, **extra):
        values = {":s": status, ":t": datetime.now(timezone.utc).isoformat(), ":one": 1}
        expression = "SET #s = :s, updated_at = :t"
        for name, value in extra.items():
            expression += f", {name} = :{name}"
            values[f":{name}"] = value
        table.update_item(
            Key={"message_id": message_id},
            UpdateExpression=expression + " ADD attempts :one",
            ExpressionAttributeNames={"#s": "status"},
            ExpressionAttributeValues=values,
        )

    try:
        text = s3.get_object(Bucket=bucket, Key=key)["Body"].read().decode("utf-8", errors="replace")
        record = parse_hl7(text)
        parsed_key = f"parsed/{record['message_id']}.json"
        s3.put_object(Bucket=bucket, Key=parsed_key, Body=json.dumps(record, separators=(",", ":")).encode("utf-8"))
        track("PARSED", parsed_key=parsed_key)
        return {"message_type": record["message_type"], "parsed_key": parsed_key}
    except Exception as error:
        s3.copy_object(Bucket=os.environ["QUARANTINE_BUCKET"], Key=key, CopySource={"Bucket": bucket, "Key": key})
        track("FAILED", error=str(error)[:300])
        raise

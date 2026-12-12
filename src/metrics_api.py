"""Answers GET /metrics with visit counts and average stay per facility from the de-identified table.
It cannot read patient_hash, because Lake Formation blocks that column for this function.
"""
import json
import os
import time

QUERY = (
    "SELECT facility_code, count(*) AS visits, "
    "round(avg(date_diff('day', admit_date, discharge_date)), 1) AS avg_stay_days "
    "FROM patient_visits GROUP BY facility_code ORDER BY visits DESC LIMIT 50"
)

# Columns that should be numbers in the answer. Everything else stays text.
NUMBER_COLUMNS = {"visits": int, "avg_stay_days": float}


def rows_to_records(rows):
    """Turns Athena's rows (the first row is the column names) into a list of dictionaries."""
    names = [cell.get("VarCharValue") for cell in rows[0]["Data"]]
    records = []
    for row in rows[1:]:
        record = {}
        for name, cell in zip(names, row["Data"]):
            value = cell.get("VarCharValue")
            if value is not None and name in NUMBER_COLUMNS:
                value = NUMBER_COLUMNS[name](value)
            record[name] = value
        records.append(record)
    return records


def lambda_handler(event, context):
    import boto3

    athena = boto3.client("athena")
    query_id = athena.start_query_execution(
        QueryString=QUERY,
        WorkGroup=os.environ["WORKGROUP"],
        QueryExecutionContext={"Database": os.environ["DATABASE"]},
    )["QueryExecutionId"]

    state = "RUNNING"
    for _ in range(25):
        state = athena.get_query_execution(QueryExecutionId=query_id)["QueryExecution"]["Status"]["State"]
        if state in ("SUCCEEDED", "FAILED", "CANCELLED"):
            break
        time.sleep(1)

    if state != "SUCCEEDED":
        return {"statusCode": 502, "body": json.dumps({"error": f"query {state}"})}

    rows = athena.get_query_results(QueryExecutionId=query_id)["ResultSet"]["Rows"]
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(rows_to_records(rows)),
    }

"""Simple HL7 v2 listener. It saves each message to S3, notes it in DynamoDB and answers with an ACK."""
import asyncio
import datetime
import os
import re

import boto3

PORT = int(os.environ.get("PORT", "2575"))
RAW_BUCKET = os.environ["RAW_BUCKET"]
TABLE_NAME = os.environ["TABLE_NAME"]

# MLLP wraps each message: start byte, the message, then two end bytes.
START = b"\x0b"
END = b"\x1c\x0d"

s3 = boto3.client("s3")
table = boto3.resource("dynamodb").Table(TABLE_NAME)


def get_control_id(message):
    """Reads MSH-10 (the message ID) from the first line. Returns None if the message is not valid."""
    first_line = re.split(r"[\r\n]+", message.strip())[0]
    fields = first_line.split("|")
    if fields[0] != "MSH" or len(fields) < 10:
        return None
    control_id = re.sub(r"[^A-Za-z0-9_-]", "", fields[9])
    return control_id or None


def make_ack(message, control_id, code):
    """Builds the reply. AA means accepted and AE means error."""
    first_line = re.split(r"[\r\n]+", message.strip())[0]
    fields = first_line.split("|") + [""] * 4
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%d%H%M%S")
    ack = (
        f"MSH|^~\\&|HDT|HDT|{fields[2]}|{fields[3]}|{now}||ACK|ACK{control_id or 'NONE'}|P|2.5\r"
        f"MSA|{code}|{control_id or ''}\r"
    )
    return START + ack.encode("utf-8") + END


def save_message(key, message):
    """Stores the original message and records that it arrived."""
    s3.put_object(Bucket=RAW_BUCKET, Key=key, Body=message.encode("utf-8"))
    now = datetime.datetime.now(datetime.timezone.utc).isoformat()
    table.update_item(
        Key={"message_id": key},
        UpdateExpression="SET #s = :s, updated_at = :t ADD attempts :one",
        ExpressionAttributeNames={"#s": "status"},
        ExpressionAttributeValues={":s": "RECEIVED", ":t": now, ":one": 1},
    )


async def handle_connection(reader, writer):
    try:
        while True:
            try:
                data = await reader.readuntil(END)
            except asyncio.IncompleteReadError:
                break
            message = data.lstrip(START).rstrip(END).decode("utf-8", errors="replace")
            control_id = get_control_id(message)
            if control_id is None:
                print("rejected: missing MSH or message ID")
                writer.write(make_ack(message, None, "AE"))
            else:
                key = f"hl7/{control_id}.hl7"
                try:
                    await asyncio.to_thread(save_message, key, message)
                    print(f"stored {key}")  # Never print the message itself.
                    writer.write(make_ack(message, control_id, "AA"))
                except Exception as error:
                    print(f"failed {key}: {type(error).__name__}")
                    writer.write(make_ack(message, control_id, "AE"))
            await writer.drain()
    finally:
        writer.close()


async def main():
    server = await asyncio.start_server(handle_connection, "0.0.0.0", PORT, limit=1024 * 1024)
    print(f"listening on port {PORT}")
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())

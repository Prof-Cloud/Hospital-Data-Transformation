"""Exports HL7 v2 messages from the public Open Sim Hospital database into .hl7 files.
All data in that database is synthetic. Connection details are in the Open Sim Hospital README.
Set OPEN_SIM_DB_URL to the NHS connection string before running.
"""
import argparse
import collections
import os
import re
import sys

import psycopg2

NAME_PATTERN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
TEXT_TYPES = ("text", "character varying", "bytea")


def check_name(name):
    if not NAME_PATTERN.match(name):
        sys.exit(f"Unsafe name: {name}")
    return name


def as_text(value):
    """Turns a database value into text. Returns None if it is empty."""
    if value is None:
        return None
    if isinstance(value, (bytes, bytearray, memoryview)):
        value = bytes(value).decode("utf-8", errors="replace")
    return str(value)


def find_message_column(cursor, schema, table):
    """Looks for the column whose values start with MSH|. Returns the column name."""
    cursor.execute(
        "SELECT column_name, data_type FROM information_schema.columns "
        "WHERE table_schema = %s AND table_name = %s ORDER BY ordinal_position",
        (schema, table),
    )
    columns = cursor.fetchall()
    if not columns:
        sys.exit(f"Table {schema}.{table} was not found or cannot be read.")

    for name, data_type in columns:
        if data_type not in TEXT_TYPES or not NAME_PATTERN.match(name):
            continue
        cursor.execute(f'SELECT "{name}" FROM "{schema}"."{table}" WHERE "{name}" IS NOT NULL LIMIT 1')
        row = cursor.fetchone()
        text = as_text(row[0]) if row else None
        if text and text.lstrip().startswith("MSH|"):
            return name

    print("Could not find a column that holds HL7 text. Columns in the table:")
    for name, data_type in columns:
        print(f"  {name} ({data_type})")
    sys.exit("Run again with --column <name> once you know which one holds the message.")


def normalise(message):
    """HL7 lines end with a carriage return. Some sources use other endings."""
    text = message.strip().replace("\r\n", "\r").replace("\n", "\r")
    return text + "\r"


def message_type(message):
    first_line = message.split("\r")[0].split("|")
    return first_line[8] if len(first_line) > 8 else "unknown"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--count", type=int, default=200)  # Small on purpose, this is an experiment.
    parser.add_argument("--out", default="hl7_samples")
    parser.add_argument("--schema", default="hl7v2")
    parser.add_argument("--table", default="messages")
    parser.add_argument("--column", default=None)
    args = parser.parse_args()

    url = os.environ.get("OPEN_SIM_DB_URL")
    if not url:
        sys.exit("Set OPEN_SIM_DB_URL to the NHS connection string from the Open Sim Hospital README.")

    schema, table = check_name(args.schema), check_name(args.table)
    connection = psycopg2.connect(url, connect_timeout=15)
    connection.set_session(readonly=True)
    cursor = connection.cursor()

    column = check_name(args.column) if args.column else find_message_column(cursor, schema, table)
    print(f"Using column {column}")

    cursor.execute(
        f'SELECT "{column}" FROM "{schema}"."{table}" WHERE "{column}" IS NOT NULL ORDER BY random() LIMIT %s',
        (args.count,),
    )
    rows = cursor.fetchall()
    connection.close()

    os.makedirs(args.out, exist_ok=True)
    types = collections.Counter()
    saved = 0
    for (value,) in rows:
        text = as_text(value)
        if not text or not text.lstrip().startswith("MSH|"):
            continue
        message = normalise(text)
        saved += 1
        types[message_type(message)] += 1
        with open(os.path.join(args.out, f"{saved:05d}.hl7"), "w", newline="") as file:
            file.write(message)

    print(f"Saved {saved} messages to {args.out}/")
    for name, number in types.most_common():
        print(f"  {name}: {number}")


if __name__ == "__main__":
    main()

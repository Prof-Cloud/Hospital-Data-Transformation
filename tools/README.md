# Open Sim Hospital sample messages

Source: Open Sim Hospital by DataRemodeler (https://github.com/dataremodeler/open-sim-hospital), Apache 2.0.
All records are synthetic. The messages use UK (NHS) conventions. Do not commit the exported files; export them again when needed.

## 1. Export messages
Copy the NHS connection string from the Open Sim Hospital README, then run this from the folder with the `.tf` files:
```bash
pip install psycopg2-binary
export OPEN_SIM_DB_URL='<NHS connection string from the README>'
python tools/export_open_sim.py --count 1000
```
The script finds the column that holds the HL7 text by itself, saves each message to `hl7_samples/`, and prints how many of each message type it saved. If it cannot find the column it lists the columns, and you can rerun with `--column <name>`.

## 2. Replay them through the listener
Test against a local listener first (see `listener/README.md`, step 4):
```bash
python tools/send_hl7.py --folder hl7_samples
```
It prints how many messages were accepted and which were rejected. A rejection usually means the message has no message ID in MSH-10. Messages with the same ID overwrite each other in S3, and versioning keeps every copy.

`python tools/send_hl7.py --count 5` still sends made-up admit messages.

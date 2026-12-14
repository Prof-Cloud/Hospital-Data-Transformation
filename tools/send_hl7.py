"""Sends HL7 messages to a listener and prints how many were accepted. Sends made-up admits, or the files in a folder."""
import argparse
import datetime
import os
import sys
import random
import socket

START = b"\x0b"
END = b"\x1c\x0d"

LAST_NAMES = ["DOE", "SMITH", "TREMBLAY", "WILSON", "SINGH", "NGUYEN", "ROY", "BROWN"]
FIRST_NAMES = ["JANE", "JOHN", "MARIE", "ALEX", "PRIYA", "LUC", "SARA", "OMAR"]
FACILITIES = ["HOSP_A", "HOSP_B", "HOSP_C"]
DIAGNOSES = [("I10", "Hypertension"), ("E11", "Diabetes"), ("J18", "Pneumonia"), ("S72", "Hip fracture")]


def build_message(number):
    now = datetime.datetime.now(datetime.timezone.utc)
    admit = now - datetime.timedelta(days=random.randint(1, 5))
    discharge = admit + datetime.timedelta(days=random.randint(1, 6))
    facility = random.choice(FACILITIES)
    code, name = random.choice(DIAGNOSES)
    control_id = f"{now:%Y%m%d%H%M%S}{number:04d}"

    visit = ["PV1"] + [""] * 45
    visit[1] = "1"
    visit[2] = "I"
    visit[3] = "3WEST^301^A"
    visit[19] = f"V{random.randint(100000, 999999)}"
    visit[44] = f"{admit:%Y%m%d%H%M%S}"
    visit[45] = f"{discharge:%Y%m%d%H%M%S}"

    segments = [
        f"MSH|^~\\&|ADT_APP|{facility}|HDT|HDT|{now:%Y%m%d%H%M%S}||ADT^A01|{control_id}|P|2.5",
        f"PID|1||{random.randint(100000, 999999)}^^^{facility}^MR||{random.choice(LAST_NAMES)}^{random.choice(FIRST_NAMES)}||"
        f"{random.randint(1940, 2015)}0{random.randint(1, 9)}1{random.randint(0, 9)}|{random.choice('MF')}|||1 MAIN ST^^TORONTO^ON^M5V1A1",
        "|".join(visit),
        f"DG1|1||{code}^{name}^ICD10",
    ]
    return "\r".join(segments) + "\r"


def load_folder(folder):
    """Reads every .hl7 file in the folder, in name order."""
    if not os.path.isdir(folder):
        sys.exit(f"The folder {folder} was not found. Run the export step first (Path B step 3).")
    messages = []
    for name in sorted(os.listdir(folder)):
        if name.endswith(".hl7"):
            with open(os.path.join(folder, name), newline="") as file:
                text = file.read().strip().replace("\r\n", "\r").replace("\n", "\r")
                messages.append(text + "\r")
    if not messages:
        sys.exit(f"The folder {folder} has no .hl7 files. Run the export step first (Path B step 3).")
    return messages


def send(host, port, messages):
    accepted = 0
    with socket.create_connection((host, port), timeout=10) as sock:
        for number, message in enumerate(messages, start=1):
            sock.sendall(START + message.encode("utf-8") + END)
            reply = b""
            while not reply.endswith(END):
                chunk = sock.recv(4096)
                if not chunk:
                    break
                reply += chunk
            if b"MSA|AA" in reply:
                accepted += 1
            else:
                print(f"message {number}: REJECTED")
    print(f"{accepted} accepted, {len(messages) - accepted} rejected")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="localhost")
    parser.add_argument("--port", type=int, default=2575)
    parser.add_argument("--count", type=int, default=5, help="How many made-up messages to send")
    parser.add_argument("--folder", default=None, help="Send the .hl7 files in this folder instead")
    args = parser.parse_args()

    if args.folder:
        messages = load_folder(args.folder)
    else:
        messages = [build_message(number) for number in range(1, args.count + 1)]
    send(args.host, args.port, messages)

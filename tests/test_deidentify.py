import json
import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "src"))
from deidentify import build_curated_record, to_date  # noqa: E402

PARSED = {
    "message_id": "MSG001", "message_type": "ADT^A01", "facility_code": "HOSP_A",
    "patient_id": "123456", "patient_name": "DOE^JANE", "dob": "19800101",
    "address": "1 MAIN ST^^TORONTO^ON^M5V1A1", "patient_class": "I",
    "visit_id": "V0001", "admit_ts": "20270104100000", "discharge_ts": "20270108120000",
    "diagnosis_code": "I10",
}


def test_no_identifying_values_remain():
    text = json.dumps(build_curated_record(PARSED, "salt"))
    for secret in ["DOE", "JANE", "19800101", "MAIN ST", "TORONTO", "123456", "V0001"]:
        assert secret not in text


def test_hash_is_repeatable_and_depends_on_salt():
    first = build_curated_record(PARSED, "salt")
    assert first["patient_hash"] == build_curated_record(PARSED, "salt")["patient_hash"]
    assert first["patient_hash"] != build_curated_record(PARSED, "other")["patient_hash"]


def test_dates_and_missing_values():
    record = build_curated_record(PARSED, "salt")
    assert record["admit_date"] == "2027-01-04"
    assert record["discharge_date"] == "2027-01-08"
    assert to_date("") is None
    assert to_date("2027") is None


def test_missing_patient_id_is_rejected():
    with pytest.raises(ValueError):
        build_curated_record({**PARSED, "patient_id": ""}, "salt")

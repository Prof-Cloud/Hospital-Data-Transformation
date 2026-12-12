import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "src"))
from parse_hl7 import parse_hl7  # noqa: E402

def make_pv1():
    """Builds the visit line field by field, so each value sits at the right position."""
    fields = ["PV1"] + [""] * 45
    fields[1] = "1"
    fields[2] = "I"
    fields[19] = "V0001"
    fields[44] = "20270104100000"
    fields[45] = "20270108120000"
    return "|".join(fields)


ADT = "\r".join([
    "MSH|^~\\&|ADT_APP|HOSP_A|HDT|HDT|20270104103000||ADT^A01|MSG001|P|2.5",
    "PID|1||123456^^^HOSP_A^MR||DOE^JANE||19800101|F|||1 MAIN ST^^TORONTO^ON^M5V1A1",
    make_pv1(),
    "DG1|1||I10^Hypertension^ICD10",
])


def test_admit_message():
    result = parse_hl7(ADT)
    assert result["message_id"] == "MSG001"
    assert result["message_type"] == "ADT^A01"
    assert result["facility_code"] == "HOSP_A"
    assert result["patient_id"] == "123456"
    assert result["visit_id"] == "V0001"
    assert result["diagnosis_code"] == "I10"
    assert result["admit_ts"] == "20270104100000"
    assert result["discharge_ts"] == "20270108120000"


def test_message_without_visit_segment():
    result = parse_hl7("MSH|^~\\&|LAB|HOSP_B|HDT|HDT|20270104||ORU^R01|MSG002|P|2.5\rPID|1||999")
    assert result["message_type"] == "ORU^R01"
    assert result["patient_class"] == ""


def test_newline_endings_work():
    assert parse_hl7(ADT.replace("\r", "\n"))["message_id"] == "MSG001"


def test_missing_msh_is_rejected():
    with pytest.raises(ValueError):
        parse_hl7("PID|1||123")


def test_missing_message_id_is_rejected():
    with pytest.raises(ValueError):
        parse_hl7("MSH|^~\\&|A|B|C|D|20270104||ADT^A01||P|2.5")

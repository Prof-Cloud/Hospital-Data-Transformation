import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "src"))
from metrics_api import QUERY, rows_to_records  # noqa: E402


def cell(value):
    return {"VarCharValue": value} if value is not None else {}


ROWS = [
    {"Data": [cell("facility_code"), cell("visits"), cell("avg_stay_days")]},
    {"Data": [cell("HOSP_A"), cell("12"), cell("3.5")]},
    {"Data": [cell("1234"), cell("2"), cell(None)]},
]


def test_numbers_are_converted_and_codes_stay_text():
    result = rows_to_records(ROWS)
    assert result[0] == {"facility_code": "HOSP_A", "visits": 12, "avg_stay_days": 3.5}
    assert result[1]["facility_code"] == "1234"
    assert result[1]["avg_stay_days"] is None


def test_header_only_gives_empty_list():
    assert rows_to_records(ROWS[:1]) == []


def test_query_never_asks_for_the_hidden_column():
    assert "patient_hash" not in QUERY

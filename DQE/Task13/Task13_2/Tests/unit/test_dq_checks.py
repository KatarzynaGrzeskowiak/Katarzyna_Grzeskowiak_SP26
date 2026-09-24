import allure
import pandas as pd
import pytest
from Utils import dq_checks

pytestmark = pytest.mark.unit


@allure.feature("Data Quality helpers")
@allure.title("Row counts: {source}/{target} -> {expected}")
@pytest.mark.parametrize(
    "source, target, expected", [(10, 10, True), (10, 9, False), (0, 0, True)]
)
def test_row_counts_match(source, target, expected):
    assert dq_checks.row_counts_match(source, target) is expected


@allure.feature("Data Quality helpers")
def test_find_duplicates_returns_all_duplicated_rows():
    df = pd.DataFrame({"id": [1, 2, 2, 3], "name": ["a", "b", "b", "c"]})
    result = dq_checks.find_duplicates(df, ["id"])
    assert list(result["id"]) == [2, 2]


@allure.feature("Data Quality helpers")
def test_find_duplicates_returns_empty_for_unique_keys():
    df = pd.DataFrame({"id": [1, 2, 3]})
    assert dq_checks.find_duplicates(df, ["id"]).empty


@allure.feature("Data Quality helpers")
def test_count_nulls_per_column():
    df = pd.DataFrame({"a": [1, None, 3], "b": ["x", "y", None], "c": [1, 2, 3]})
    assert dq_checks.count_nulls(df, ["a", "b", "c"]) == {"a": 1, "b": 1, "c": 0}


@allure.feature("Data Quality helpers")
def test_find_orphans_detects_missing_parent():
    parent = pd.DataFrame({"client_id": [1, 2]})
    child = pd.DataFrame({"sale_id": [10, 11, 12], "client_id": [1, 2, 99]})
    orphans = dq_checks.find_orphans(child, parent, "client_id", "client_id")
    assert list(orphans["sale_id"]) == [12]


@allure.feature("Data Quality helpers")
def test_find_scd2_overlaps_detects_overlapping_periods():
    df = pd.DataFrame(
        {
            "client_id": [1, 1, 2, 2],
            "valid_from": ["2020-01-01", "2021-01-01", "2020-01-01", "2020-06-01"],
            "valid_to": ["2021-01-01", "9999-12-31", "2020-12-31", "9999-12-31"],
        }
    )
    assert dq_checks.find_scd2_overlaps(df, "client_id", "valid_from", "valid_to") == [
        2
    ]


@allure.feature("Data Quality helpers")
def test_values_out_of_range():
    series = pd.Series([-1, 0, 5, 1000, 1001])
    assert list(dq_checks.values_out_of_range(series, 1, 1000)) == [-1, 0, 1001]

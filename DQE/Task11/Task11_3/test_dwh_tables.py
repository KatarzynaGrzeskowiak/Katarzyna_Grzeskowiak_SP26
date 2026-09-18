import os

import allure
import pytest
import yaml


def load_cases(section):
    """Reads a list of test cases (name, sql, expected) from the config file."""
    config_path = os.path.join(os.path.dirname(__file__), "config_sql.yaml")
    with open(config_path, "r") as stream:
        return yaml.safe_load(stream)[section]


SMOKE_CASES = load_cases("smoke_tests")
CRITICAL_CASES = load_cases("critical_tests")


def run_check(cursor, case):
    """Executes the SQL from the config and compares the result with expected."""
    allure.dynamic.title(case["name"])
    with allure.step(f"Execute SQL: {case['sql']}"):
        cursor.execute(case["sql"])
        actual = cursor.fetchone()[0]
    with allure.step(f"Compare actual ({actual}) with expected ({case['expected']})"):
        assert actual == case["expected"]


@allure.feature("DWH tables")
@allure.story("Smoke - presence of objects")
@pytest.mark.smoke
@pytest.mark.parametrize("case", SMOKE_CASES, ids=[c["name"] for c in SMOKE_CASES])
def test_objects_presence(db_cursor, case):
    run_check(db_cursor, case)


@allure.feature("DWH tables")
@allure.story("Critical path - data integrity")
@pytest.mark.critical
@pytest.mark.parametrize(
    "case", CRITICAL_CASES, ids=[c["name"] for c in CRITICAL_CASES]
)
def test_critical_path(db_cursor, case):
    run_check(db_cursor, case)

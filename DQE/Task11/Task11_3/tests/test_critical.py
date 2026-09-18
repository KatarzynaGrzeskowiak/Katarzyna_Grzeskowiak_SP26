import allure
import pytest
from sql_config import load_cases

CRITICAL_CASES = load_cases("critical_tests")


@allure.feature("DWH tables")
@allure.story("Critical path - data integrity")
@pytest.mark.critical
@pytest.mark.parametrize(
    "case", CRITICAL_CASES, ids=[case["name"] for case in CRITICAL_CASES]
)
def test_critical_path(run_sql, case):
    allure.dynamic.title(case["name"])
    actual = run_sql(case["sql"])
    with allure.step(f"Compare actual ({actual}) with expected"):
        assert (
            actual == case["expected"]
        ), f"{case['name']}: expected {case['expected']}, got {actual}"

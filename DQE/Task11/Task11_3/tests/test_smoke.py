import allure
import pytest
from sql_config import load_cases

SMOKE_CASES = load_cases("smoke_tests")


@allure.feature("DWH tables")
@allure.story("Smoke - presence of objects")
@pytest.mark.smoke
@pytest.mark.parametrize(
    "case", SMOKE_CASES, ids=[case["name"] for case in SMOKE_CASES]
)
def test_objects_presence(run_sql, case):
    allure.dynamic.title(case["name"])
    actual = run_sql(case["sql"])
    with allure.step(f"Compare actual ({actual}) with expected"):
        assert (
            actual == case["expected"]
        ), f"{case['name']}: expected {case['expected']}, got {actual}"

import allure
import pytest

pytestmark = pytest.mark.ui


@pytest.mark.skip(reason="page changed")
@allure.feature("Power BI: Income statements")
def test_01_open_decomposition_tree_visualization(income_statements_page):
    income_statements_page.switch_to_report_frame()
    assert income_statements_page.get_revenue_report_title() == "REVENUE (in billions)"

import pytest
from Pages.captureReportViewsPage import CaptureReportViewsPage
from Pages.incomeStatementsReportPage import IncomeStatementsReportPage


@pytest.fixture
def income_statements_page(driver, selenium_config):
    driver.get(selenium_config["report_uri"])
    page = IncomeStatementsReportPage(driver, selenium_config["delay"])
    page.open_power_bi_report()
    return page


@pytest.fixture
def capture_report_views_page(driver, selenium_config):
    page = CaptureReportViewsPage(driver, selenium_config["delay"])
    page.open_capture_report_views_section(
        selenium_config["gallery_uri"], selenium_config["capture_report_views_uri"]
    )
    return page

import allure
import pytest
from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from Utils.config_reader import get_selenium_config


def pytest_addoption(parser):
    parser.addoption(
        "--headless",
        action="store_true",
        default=False,
        help="Run Chrome in headless mode",
    )


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    """Store the result of each phase on the test item (used to take screenshots on failure)."""
    outcome = yield
    report = outcome.get_result()
    setattr(item, f"rep_{report.when}", report)


@pytest.fixture(scope="session")
def selenium_config():
    return get_selenium_config()


@pytest.fixture
def driver(request, selenium_config):
    options = Options()
    if request.config.getoption("--headless") or selenium_config.get("headless"):
        options.add_argument("--headless=new")
    options.add_argument("--window-size=1920,1080")
    web_driver = webdriver.Chrome(
        options=options
    )  # Selenium Manager downloads the driver automatically
    yield web_driver
    report = getattr(request.node, "rep_call", None)
    if report is not None and report.failed:
        allure.attach(
            web_driver.get_screenshot_as_png(),
            name="screenshot on failure",
            attachment_type=allure.attachment_type.PNG,
        )
    web_driver.quit()

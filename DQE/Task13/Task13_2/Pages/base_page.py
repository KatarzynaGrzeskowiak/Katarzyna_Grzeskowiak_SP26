import time

from selenium.common.exceptions import StaleElementReferenceException, TimeoutException
from selenium.webdriver.common.by import By


class BasePage:
    """Common helpers. Embedded content (e.g. Power BI showcases) may live inside
    nested iframes, so elements are searched in the page and, if needed, in iframes."""

    MAX_FRAME_DEPTH = 2

    def __init__(self, driver, delay):
        self.driver = driver
        self.delay = delay

    def open(self, url):
        self.driver.get(url)

    def _search(self, locator, depth):
        found = self.driver.find_elements(*locator)
        if found:
            return found[0]
        if depth == 0:
            return None
        for index in range(len(self.driver.find_elements(By.TAG_NAME, "iframe"))):
            self.driver.switch_to.frame(index)
            result = self._search(locator, depth - 1)
            if result is not None:
                return result
            self.driver.switch_to.parent_frame()
        return None

    def find_in_any_frame(self, locator):
        """Wait until the element exists in the page or in one of its iframes.
        The driver stays switched to the frame where the element was found."""
        deadline = time.time() + self.delay
        while time.time() < deadline:
            self.driver.switch_to.default_content()
            element = self._search(locator, self.MAX_FRAME_DEPTH)
            if element is not None:
                return element
            time.sleep(0.5)
        raise TimeoutException(f"Element {locator} not found within {self.delay}s")

    def wait_until_visible(self, locator):
        deadline = time.time() + self.delay
        while time.time() < deadline:
            try:
                element = self.find_in_any_frame(locator)
                if element.is_displayed():
                    return element
            except (StaleElementReferenceException, TimeoutException):
                pass
            time.sleep(0.5)
        raise TimeoutException(f"Element {locator} is not visible within {self.delay}s")

    def is_visible(self, locator):
        try:
            self.wait_until_visible(locator)
            return True
        except TimeoutException:
            return False

    def click(self, locator):
        self.wait_until_visible(locator).click()

    def get_text(self, locator):
        return self.wait_until_visible(locator).text.strip()

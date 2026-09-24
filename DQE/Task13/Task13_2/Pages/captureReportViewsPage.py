from Pages.base_page import BasePage
from selenium.common.exceptions import TimeoutException
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait as WDW


class CaptureReportViewsPage(BasePage):
    """Power BI playground -> 'Capture report views' showcase."""

    # gallery
    CAPTURE_REPORT_VIEWS_CARD = (
        By.XPATH,
        "//a[contains(@href, 'capture-report-views')]",
    )

    # showcase toolbar and header
    HEADER = (By.ID, "contoso-header")
    CAPTURE_VIEW_BUTTON = (By.ID, "capture-btn")
    SAVED_VIEWS_BUTTON = (By.ID, "display-btn")
    REPORT_CONTAINER = (By.ID, "report-container")

    # 'Capture view' dialog
    DIALOG_TITLE = (By.ID, "my-modal-label")
    SAVE_TO_MY_VIEWS_TAB = (By.ID, "save-view-btn")
    COPY_LINK_TAB = (By.ID, "copy-link-btn")

    def open_capture_report_views_section(self, gallery_url, direct_url):
        """Open the gallery and move to the 'capture-report-views' section.
        Falls back to the direct URL if the gallery card cannot be clicked."""
        self.open(gallery_url)
        try:
            card = WDW(self.driver, self.delay).until(
                EC.element_to_be_clickable(self.CAPTURE_REPORT_VIEWS_CARD)
            )
            card.click()
            WDW(self.driver, self.delay).until(EC.url_contains("capture-report-views"))
        except TimeoutException:
            self.open(direct_url)

    def is_capture_view_button_visible(self):
        return self.is_visible(self.CAPTURE_VIEW_BUTTON)

    def get_capture_view_button_text(self):
        return self.get_text(self.CAPTURE_VIEW_BUTTON)

    def is_saved_views_button_visible(self):
        return self.is_visible(self.SAVED_VIEWS_BUTTON)

    def get_saved_views_button_text(self):
        return self.get_text(self.SAVED_VIEWS_BUTTON)

    def open_capture_view_dialog(self):
        self.click(self.CAPTURE_VIEW_BUTTON)

    def get_dialog_title(self):
        return self.get_text(self.DIALOG_TITLE)

    def get_dialog_tab_texts(self):
        return [
            self.get_text(self.SAVE_TO_MY_VIEWS_TAB),
            self.get_text(self.COPY_LINK_TAB),
        ]

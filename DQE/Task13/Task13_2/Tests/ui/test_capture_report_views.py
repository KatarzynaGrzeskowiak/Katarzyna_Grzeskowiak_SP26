import allure
import pytest

pytestmark = pytest.mark.ui


@allure.feature("Power BI playground: Capture report views")
@allure.title("Toolbar shows the 'Capture view' and 'Saved views' buttons")
def test_02_toolbar_buttons_are_displayed(capture_report_views_page):
    page = capture_report_views_page
    assert (
        page.is_capture_view_button_visible()
    ), "'Capture view' button is not displayed"
    assert page.get_capture_view_button_text() == "Capture view"
    assert page.is_saved_views_button_visible(), "'Saved views' button is not displayed"
    assert page.get_saved_views_button_text() == "Saved views"


@allure.feature("Power BI playground: Capture report views")
@allure.title("'Capture view' opens a dialog with the expected title and tabs")
def test_03_capture_view_dialog_title_and_tabs(capture_report_views_page):
    page = capture_report_views_page
    page.open_capture_view_dialog()
    assert page.get_dialog_title() == "What would you like to do with this view?"
    assert page.get_dialog_tab_texts() == ["Save to 'My Views'", "Copy Link"]

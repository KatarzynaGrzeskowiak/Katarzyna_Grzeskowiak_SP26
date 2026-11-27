from selenium import webdriver
from selenium.common.exceptions import TimeoutException
from selenium.webdriver.common.by import By
from selenium.webdriver.common.keys import Keys
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

URL = "https://www.google.com"
SEARCH_TEXT = "Selenium"
SCREENSHOT_FILE = "task4_execution_results.png"


driver = webdriver.Chrome()

try:
    driver.maximize_window()

    driver.implicitly_wait(5)

    driver.get(URL)

    try:
        WebDriverWait(driver, 5).until(
            EC.element_to_be_clickable((By.ID, "L2AGLb"))
        ).click()
    except TimeoutException:
        pass

    search_field = WebDriverWait(driver, 15).until(
        EC.element_to_be_clickable((By.NAME, "q"))
    )

    search_field.send_keys(SEARCH_TEXT)
    search_field.send_keys(Keys.ENTER)

    # 120 seconds gives enough time if Google shows human verification
    first_heading = WebDriverWait(driver, 120).until(
        EC.element_to_be_clickable((By.CSS_SELECTOR, "a h3"))
    )

    first_result_title = first_heading.text

    first_link = first_heading.find_element(
        By.XPATH,
        "./ancestor::a[1]",
    )

    first_link.click()

    WebDriverWait(driver, 15).until(
        lambda browser: browser.execute_script("return document.readyState")
        == "complete"
    )

    print(f"Search phrase: {SEARCH_TEXT}")
    print(f"Opened first result: {first_result_title}")
    print(f"Page title: {driver.title}")
    print(f"Current URL: {driver.current_url}")
    print("SUCCESS")

    driver.save_screenshot(SCREENSHOT_FILE)

    print(f"Screenshot saved as: {SCREENSHOT_FILE}")

finally:
    driver.quit()

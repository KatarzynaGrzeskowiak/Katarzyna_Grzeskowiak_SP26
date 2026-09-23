from selenium import webdriver

GOOGLE_URL = "https://www.google.com"


def open_google_in_chrome():
    driver = webdriver.Chrome()

    try:
        driver.get(GOOGLE_URL)
        print(f"Chrome page title: {driver.title}")
    finally:
        driver.quit()


def open_google_in_firefox():
    # Selenium automatically will download and handle the geckodriver
    driver = webdriver.Firefox()

    try:
        driver.get(GOOGLE_URL)
        print(f"Firefox page title: {driver.title}")
    finally:
        driver.quit()


if __name__ == "__main__":
    open_google_in_chrome()
    open_google_in_firefox()

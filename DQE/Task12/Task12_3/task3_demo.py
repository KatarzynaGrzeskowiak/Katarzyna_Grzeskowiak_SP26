from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support.relative_locator import locate_with

URL = "https://phptravels.com/demo/"


def check_unique(driver, locator_type, name, by, value):
    elements = driver.find_elements(by, value)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    print(f"PASS | {locator_type:<18} | {name:<25} | {by} = {value}")


def check_relative(driver, name, locator, expected_placeholder):
    elements = driver.find_elements(locator)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    actual_ph = elements[0].get_attribute("placeholder")
    assert actual_ph == expected_placeholder, (
        f"{name}: expected placeholder '{expected_placeholder}', "
        f"found '{actual_ph}'"
    )

    print(f"PASS | RELATIVE LOCATOR   | {name}")


driver = webdriver.Chrome()

try:
    driver.implicitly_wait(10)
    driver.maximize_window()
    driver.get(URL)

    locators = [
        # 1. CLASS NAME
        (
            "CLASS NAME",
            "Company Name Class",
            By.CLASS_NAME,
            "company_name",
        ),
        (
            "CLASS NAME",
            "WhatsApp Number Class",
            By.CLASS_NAME,
            "whatsapp_number",
        ),
        # 2. ID
        (
            "ID",
            "Captcha Answer Box",
            By.ID,
            "number",
        ),
        (
            "ID",
            "Submit Demo Button ID",
            By.ID,
            "demo",
        ),
        # 3. NAME
        (
            "NAME",
            "Viewport Meta Tag",
            By.NAME,
            "viewport",
        ),
        (
            "NAME",
            "Robots Meta Tag",
            By.NAME,
            "robots",
        ),
        # 4. CSS SELECTOR
        (
            "CSS SELECTOR",
            "First Name Field CSS",
            By.CSS_SELECTOR,
            "input.first_name",
        ),
        (
            "CSS SELECTOR",
            "Email Address Field CSS",
            By.CSS_SELECTOR,
            "input.email",
        ),
        # 5. XPATH
        (
            "XPATH",
            "Business Name Field XPath",
            By.XPATH,
            "//input[@placeholder='Enter business name']",
        ),
        (
            "XPATH",
            "Country Select Dropdown",
            By.XPATH,
            "//select[contains(@class, 'country_id')]",
        ),
    ]

    for locator_type, name, by, value in locators:
        check_unique(driver, locator_type, name, by, value)

    last_name_relative = (
        locate_with(By.TAG_NAME, "input")
        .to_right_of({By.CLASS_NAME: "first_name"})
        .above({By.CLASS_NAME: "company_name"})
    )
    check_relative(
        driver,
        "Last Name (Relative)",
        last_name_relative,
        "Enter last name",
    )

    email_relative = (
        locate_with(By.TAG_NAME, "input")
        .below({By.CLASS_NAME: "whatsapp_number"})
        .above({By.ID: "demo"})
    )
    check_relative(
        driver,
        "Email (Relative)",
        email_relative,
        "Enter email address",
    )

    print("\nSUCCESS: All 12 locators for Demo page passed!")

finally:
    driver.quit()

from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support.relative_locator import locate_with

URL = "https://phptravels.org/register.php"


def check_unique(driver, locator_type, name, by, value):
    elements = driver.find_elements(by, value)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    print(f"PASS | {locator_type} | {name} | " f"{by} = {value}")


def check_relative(driver, name, locator, expected_id):
    elements = driver.find_elements(locator)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    assert elements[0].get_attribute("id") == expected_id, (
        f"{name}: expected id '{expected_id}', "
        f"found '{elements[0].get_attribute('id')}'"
    )

    print(f"PASS | RELATIVE LOCATOR | {name}")


driver = webdriver.Chrome()

try:
    driver.implicitly_wait(10)
    driver.maximize_window()
    driver.get(URL)

    locators = [
        (
            "CLASS NAME",
            "Email icon",
            By.CLASS_NAME,
            "fa-envelope",
        ),
        (
            "CLASS NAME",
            "Postcode icon",
            By.CLASS_NAME,
            "fa-certificate",
        ),
        (
            "ID",
            "First Name",
            By.ID,
            "inputFirstName",
        ),
        (
            "ID",
            "Last Name",
            By.ID,
            "inputLastName",
        ),
        (
            "NAME",
            "Email",
            By.NAME,
            "email",
        ),
        (
            "NAME",
            "Phone Number",
            By.NAME,
            "phonenumber",
        ),
        (
            "CSS SELECTOR",
            "Company Name",
            By.CSS_SELECTOR,
            "#inputCompanyName",
        ),
        (
            "CSS SELECTOR",
            "Street Address",
            By.CSS_SELECTOR,
            "#inputAddress1",
        ),
        (
            "XPATH",
            "City",
            By.XPATH,
            "//input[@id='inputCity']",
        ),
        (
            "XPATH",
            "Postcode",
            By.XPATH,
            "//input[@id='inputPostcode']",
        ),
    ]

    for locator_type, name, by, value in locators:
        check_unique(
            driver,
            locator_type,
            name,
            by,
            value,
        )

    last_name = (
        locate_with(By.TAG_NAME, "input")
        .to_right_of({By.ID: "inputFirstName"})
        .above({By.ID: "inputEmail"})
        .near({By.ID: "inputFirstName"}, 50)
    )

    check_relative(
        driver,
        "Last Name",
        last_name,
        "inputLastName",
    )

    phone_number = (
        locate_with(By.TAG_NAME, "input")
        .to_right_of({By.ID: "inputEmail"})
        .below({By.ID: "inputLastName"})
        .above({By.ID: "inputCompanyName"})
    )

    check_relative(
        driver,
        "Phone Number",
        phone_number,
        "inputPhone",
    )

    print("\nSUCCESS: all 12 locators passed.")

finally:
    driver.quit()

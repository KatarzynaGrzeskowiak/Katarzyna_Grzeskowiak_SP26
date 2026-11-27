from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support.relative_locator import locate_with

URL = "https://phptravels.com/blog/"


def check_unique(driver, locator_type, name, by, value):
    elements = driver.find_elements(by, value)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    print(f"PASS | {locator_type:<18} | {name:<25} | {by} = {value}")


def check_relative(driver, name, locator):
    elements = driver.find_elements(locator)

    assert len(elements) == 1, (
        f"{name}: expected exactly 1 element, " f"found {len(elements)}"
    )

    print(f"PASS | RELATIVE LOCATOR   | {name}")


driver = webdriver.Chrome()

try:
    driver.implicitly_wait(10)
    driver.maximize_window()
    driver.get(URL)

    locators = [
        (
            "CLASS NAME",
            "Blog Featured Media",
            By.CLASS_NAME,
            "blog-featured-media",
        ),
        (
            "CLASS NAME",
            "Blog Search Shell",
            By.CLASS_NAME,
            "blog-search-shell",
        ),
        (
            "ID",
            "Blog Search Input ID",
            By.ID,
            "blog-search",
        ),
        (
            "ID",
            "Header Search Button ID",
            By.ID,
            "searchBtn",
        ),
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
        (
            "CSS SELECTOR",
            "Blog Search Input CSS",
            By.CSS_SELECTOR,
            "input#blog-search",
        ),
        (
            "CSS SELECTOR",
            "Featured Media Link CSS",
            By.CSS_SELECTOR,
            "a.blog-featured-media",
        ),
        (
            "XPATH",
            "Blog Search Placeholder XPath",
            By.XPATH,
            "//input[@placeholder='Search articles...']",
        ),
        (
            "XPATH",
            "First Topic Button XPath",
            By.XPATH,
            "(//button[contains(@class, 'blog-topic')])[1]",
        ),
    ]

    for locator_type, name, by, value in locators:
        check_unique(driver, locator_type, name, by, value)

    header_search_relative = locate_with(By.ID, "searchBtn").above(
        {By.CLASS_NAME: "blog-search-shell"}
    )
    check_relative(
        driver,
        "Header Search Button (Relative)",
        header_search_relative,
    )

    search_input_relative = locate_with(By.ID, "blog-search").above(
        {By.CLASS_NAME: "blog-featured-media"}
    )
    check_relative(
        driver,
        "Blog Search Input (Relative)",
        search_input_relative,
    )

    print("\nSUCCESS: All 12 locators for Blog page passed!")

finally:
    driver.quit()

import os

import pytest
import yaml


def get_numbers_data(config_name):
    with open(config_name, "r") as stream:
        config = yaml.safe_load(stream)
    return config["cases"]


# Build the path relative to this file, so tests work from any directory
CONFIG_PATH = os.path.join(os.path.dirname(__file__), "config.yaml")
CASES = get_numbers_data(CONFIG_PATH)


def add_numbers(a, b, c):
    try:
        return a + b + c
    except TypeError:
        raise "Please check the parameters. All of them must be numeric"


# Test case names are taken from the config file (case_name)
CASE_IDS = [case["case_name"] for case in CASES]


@pytest.mark.smoke
@pytest.mark.parametrize("case", CASES, ids=CASE_IDS)
def test_add_numbers(case):
    a, b, c = case["input"]
    result = add_numbers(a, b, c)
    assert (
        result == case["expected"]
    ), f"{case['case_name']}: expected {case['expected']}, got {result}"


# NOTE: in the original template this test was called test_add_floats,
# but the task description requires the name test_add_invalid_types,
# so it was renamed according to the task.
# Verify that the specific exception type (TypeError) is raised
# for invalid input
@pytest.mark.critical
def test_add_invalid_types():
    a, b, c = "a", 2, 1
    with pytest.raises(TypeError):
        add_numbers(a, b, c)

import time

import pytest


@pytest.fixture(scope="session", autouse=True)
def track_suite_time():
    """Tracks the execution time of the whole test suite.

    scope="session" + autouse=True -> runs automatically, exactly once.
    """
    start = time.time()
    print("\n[SUITE] Start of the test suite")
    yield
    end = time.time()
    print(f"\n[SUITE] Whole suite execution time: {end - start:.2f} seconds")


@pytest.fixture()
def track_test_time():
    """Tracks the execution time of a single test.

    scope="function" is the default.
    """
    start = time.time()
    yield
    end = time.time()
    print(f"\n[TEST] Test execution time: {end - start:.2f} seconds")


def add_numbers(a, b):
    return a + b


def test_add_two_positive_numbers(track_test_time):
    a, b = 3, 5
    result = add_numbers(a, b)
    time.sleep(2)
    assert result == 8


def test_add_two_negative_numbers(track_test_time):
    a, b = -3, -5
    result = add_numbers(a, b)
    time.sleep(3)
    assert result == -8


# The last test intentionally does NOT use track_test_time
def test_add_negative_and_positive_numbers():
    a, b = -3, 5
    result = add_numbers(a, b)
    time.sleep(10)
    assert result == 2

import os
import shutil
import subprocess

import allure
import psycopg2
import pytest

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

# Global configs
DB_CONFIG = {
    "database": "dwh_hw_db",
    "user": "postgres",
    "password": "I1post2gres3!",
    "host": "localhost",
    "port": "5432",
}
ALLURE_REPORTS_DIR = os.path.join(BASE_DIR, "allure-reports")


@pytest.fixture(scope="session")
def db_cursor():
    """Opens one DB connection for the whole session, closes it in teardown.

    Session scope is safe here: tests only run read-only SELECT queries
    and autocommit is on, so a failed query cannot break the next tests.
    """
    with allure.step("Connect to the database dwh_hw_db"):
        conn = psycopg2.connect(**DB_CONFIG)
        conn.autocommit = True
        cursor = conn.cursor()
    yield cursor
    # Teardown: close cursor and connection
    with allure.step("Close the database connection"):
        cursor.close()
        conn.close()


@pytest.fixture()
def run_sql(db_cursor):
    """Returns a function that executes SQL and returns the first value."""

    def _run(sql):
        with allure.step(f"Execute SQL: {sql}"):
            db_cursor.execute(sql)
            return db_cursor.fetchone()[0]

    return _run


@pytest.hookimpl(trylast=True)
def pytest_sessionfinish(session, exitstatus):
    """Generates a single-file Allure report right after the test run."""
    results_dir = getattr(session.config.option, "allure_report_dir", None)
    if not results_dir:
        return  # run without --alluredir, nothing to generate

    # Report name depends on the marker expression used in the run
    markexpr = (session.config.option.markexpr or "").strip()
    report_name = markexpr if markexpr in ("smoke", "critical") else "full"
    report_dir = os.path.join(ALLURE_REPORTS_DIR, report_name)

    allure_cmd = shutil.which("allure")
    if allure_cmd is None:
        print("\n[ALLURE] 'allure' not found - report was not generated")
        return

    subprocess.run(
        [
            allure_cmd,
            "generate",
            results_dir,
            "-o",
            report_dir,
            "--clean",
            "--single-file",
        ],
        check=False,
    )
    report_file = os.path.join(report_dir, "index.html")
    print(f"\n[ALLURE] Report generated: {report_file}")

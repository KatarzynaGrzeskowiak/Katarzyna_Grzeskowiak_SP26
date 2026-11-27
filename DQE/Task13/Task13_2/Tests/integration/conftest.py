import sqlite3

import pandas as pd
import pytest
from Utils.config_reader import get_db_config


@pytest.fixture(scope="module")
def db_connection():
    """DWH/DM database. Default: in-memory SQLite seeded with a small sample.
    Replace the body with a connection to the real DWH when it is available."""
    config = get_db_config()
    connection = sqlite3.connect(config["database"])
    connection.executescript(
        """
        CREATE TABLE dwh_clients (
            client_id INTEGER, client_last_name TEXT,
            valid_from TEXT, valid_to TEXT, is_active INTEGER);
        CREATE TABLE dwh_sales (
            sale_id INTEGER PRIMARY KEY, client_id INTEGER, product_id INTEGER,
            quantity INTEGER, total_cost REAL);
        CREATE TABLE dm_main_dashboard (
            sale_id INTEGER PRIMARY KEY, client_id INTEGER,
            quantity INTEGER, total_cost REAL);

        INSERT INTO dwh_clients VALUES
            (1, 'Kowalski', '2020-01-01', '9999-12-31', 1),
            (2, 'Nowak',    '2020-01-01', '2022-01-01', 0),
            (2, 'Nowak-Lis','2022-01-01', '9999-12-31', 1),
            (3, 'Zielinski','2021-05-01', '9999-12-31', 1);

        INSERT INTO dwh_sales VALUES
            (1, 1, 100, 2, 200.0), (2, 2, 101, 1, 50.0), (3, 3, 100, 5, 500.0),
            (4, 1, 102, 10, 90.0), (5, 3, 101, 3, 150.0);

        INSERT INTO dm_main_dashboard
            SELECT sale_id, client_id, quantity, total_cost FROM dwh_sales;
    """
    )
    connection.commit()
    yield connection
    connection.close()


@pytest.fixture(scope="module")
def query(db_connection):
    """Helper returning a pandas DataFrame for a SQL query."""

    def _query(sql: str) -> pd.DataFrame:
        return pd.read_sql_query(sql, db_connection)

    return _query

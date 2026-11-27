"""Integration tests: DWH -> DM data quality checks (Smoke / Critical / Extended paths)."""
import allure
import pytest
from Utils import dq_checks

pytestmark = pytest.mark.integration


@allure.feature("Data Quality: Smoke path")
@allure.title("Table {table} exists and is not empty")
@pytest.mark.parametrize("table", ["dwh_clients", "dwh_sales", "dm_main_dashboard"])
def test_smoke_table_is_not_empty(query, table):
    assert query(f"SELECT COUNT(*) AS cnt FROM {table}")["cnt"][0] > 0


@allure.feature("Data Quality: Critical path")
def test_critical_row_count_dwh_equals_dm(query):
    dwh = int(query("SELECT COUNT(*) AS cnt FROM dwh_sales")["cnt"][0])
    dm = int(query("SELECT COUNT(*) AS cnt FROM dm_main_dashboard")["cnt"][0])
    assert dq_checks.row_counts_match(dwh, dm)


@allure.feature("Data Quality: Critical path")
def test_critical_no_duplicate_primary_keys_in_dm(query):
    dm = query("SELECT * FROM dm_main_dashboard")
    assert dq_checks.find_duplicates(dm, ["sale_id"]).empty


@allure.feature("Data Quality: Critical path")
def test_critical_mandatory_columns_have_no_nulls(query):
    dm = query("SELECT * FROM dm_main_dashboard")
    nulls = dq_checks.count_nulls(
        dm, ["sale_id", "client_id", "quantity", "total_cost"]
    )
    assert all(count == 0 for count in nulls.values()), nulls


@allure.feature("Data Quality: Critical path")
def test_critical_referential_integrity_dm_to_clients(query):
    dm = query("SELECT * FROM dm_main_dashboard")
    clients = query("SELECT DISTINCT client_id FROM dwh_clients")
    assert dq_checks.find_orphans(dm, clients, "client_id", "client_id").empty


@allure.feature("Data Quality: Critical path")
def test_critical_total_cost_dwh_equals_dm(query):
    dwh = query("SELECT SUM(total_cost) AS s FROM dwh_sales")["s"][0]
    dm = query("SELECT SUM(total_cost) AS s FROM dm_main_dashboard")["s"][0]
    assert dwh == pytest.approx(dm)


@allure.feature("Data Quality: Critical path")
def test_critical_exactly_one_active_scd2_version_per_client(query):
    active = query(
        "SELECT client_id, SUM(is_active) AS active FROM dwh_clients GROUP BY client_id"
    )
    assert (active["active"] == 1).all()


@allure.feature("Data Quality: Extended path")
def test_extended_scd2_validity_periods_do_not_overlap(query):
    clients = query("SELECT * FROM dwh_clients")
    assert (
        dq_checks.find_scd2_overlaps(clients, "client_id", "valid_from", "valid_to")
        == []
    )


@allure.feature("Data Quality: Extended path")
def test_extended_quantity_is_within_valid_range(query):
    dm = query("SELECT * FROM dm_main_dashboard")
    assert dq_checks.values_out_of_range(dm["quantity"], 1, 1000).empty

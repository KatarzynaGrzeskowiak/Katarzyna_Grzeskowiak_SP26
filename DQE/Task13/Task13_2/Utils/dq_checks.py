"""Reusable data quality checks (pandas based). They implement the check types
from the DQ Strategy: row counts, key uniqueness, NULLs, referential integrity,
SCD2 validity periods and value ranges."""
import pandas as pd


def row_counts_match(source_count: int, target_count: int) -> bool:
    return source_count == target_count


def find_duplicates(df: pd.DataFrame, key_columns: list) -> pd.DataFrame:
    """Rows whose key (natural or primary) occurs more than once."""
    return df[df.duplicated(subset=key_columns, keep=False)]


def count_nulls(df: pd.DataFrame, columns: list) -> dict:
    """Number of NULL / NaN values per mandatory column."""
    return {column: int(df[column].isna().sum()) for column in columns}


def find_orphans(
    child: pd.DataFrame, parent: pd.DataFrame, child_key: str, parent_key: str
) -> pd.DataFrame:
    """Child rows without a matching parent (referential integrity)."""
    return child[~child[child_key].isin(parent[parent_key])]


def find_scd2_overlaps(
    df: pd.DataFrame, key_column: str, valid_from: str, valid_to: str
) -> list:
    """Keys whose SCD2 validity periods overlap (next version starts before previous ends)."""
    overlapping = []
    for key, group in df.sort_values([key_column, valid_from]).groupby(key_column):
        previous_end = None
        for _, row in group.iterrows():
            if previous_end is not None and row[valid_from] < previous_end:
                overlapping.append(key)
                break
            previous_end = row[valid_to]
    return overlapping


def values_out_of_range(series: pd.Series, min_value, max_value) -> pd.Series:
    return series[(series < min_value) | (series > max_value)]

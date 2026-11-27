from pathlib import Path

import yaml

CONFIG_PATH = Path(__file__).resolve().parent.parent / "config_sql.yaml"


def load_cases(section):
    """Reads a list of test cases (name, sql, expected) from the config."""
    with open(CONFIG_PATH, "r") as stream:
        return yaml.safe_load(stream)[section]

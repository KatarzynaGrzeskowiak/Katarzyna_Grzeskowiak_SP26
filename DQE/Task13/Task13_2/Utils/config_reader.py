from pathlib import Path

import yaml

CONFIG_DIR = Path(__file__).resolve().parent.parent / "Configs"


def get_config(config_name: str) -> dict:
    """Return the 'global' section of a YAML file from the Configs folder."""
    with open(CONFIG_DIR / config_name, "r", encoding="utf-8") as stream:
        return yaml.safe_load(stream)["global"]


def get_selenium_config() -> dict:
    return get_config("config_selenium.yaml")


def get_db_config() -> dict:
    return get_config("config_db.yaml")

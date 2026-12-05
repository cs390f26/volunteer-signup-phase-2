"""Load and validate the settings required by the application."""

import os

from dotenv import load_dotenv

REQUIRED_SETTINGS = (
    "AWS_DEFAULT_REGION",
    "EVENTS_TABLE_NAME",
    "ROLES_TABLE_NAME",
    "SHIFTS_TABLE_NAME",
)


def ensure_settings() -> dict[str, str]:
    """Load .env and return all required application settings."""
    load_dotenv()

    missing = [name for name in REQUIRED_SETTINGS if not os.environ.get(name)]
    if missing:
        raise RuntimeError(
            "Missing required settings: " + ", ".join(missing)
        )

    settings = {name: os.environ[name] for name in REQUIRED_SETTINGS}
    endpoint = os.environ.get("DYNAMODB_ENDPOINT_URL")
    if endpoint:
        settings["DYNAMODB_ENDPOINT_URL"] = endpoint
    return settings
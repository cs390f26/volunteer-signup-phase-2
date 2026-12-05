from moto import mock_aws

from volunteer_signup.config import ensure_settings
from volunteer_signup.db import Database


def test_production_settings_do_not_require_local_endpoint_or_keys(monkeypatch):
    monkeypatch.setattr("volunteer_signup.config.settings.load_dotenv", lambda: None)
    for name in (
        "AWS_ACCESS_KEY_ID",
        "AWS_SECRET_ACCESS_KEY",
        "DYNAMODB_ENDPOINT_URL",
    ):
        monkeypatch.delenv(name, raising=False)

    settings = ensure_settings()

    assert "AWS_ACCESS_KEY_ID" not in settings
    assert "AWS_SECRET_ACCESS_KEY" not in settings
    assert "DYNAMODB_ENDPOINT_URL" not in settings

    with mock_aws():
        database = Database(settings)

    assert database.client.meta.endpoint_url == (
        "https://dynamodb.us-east-1.amazonaws.com"
    )

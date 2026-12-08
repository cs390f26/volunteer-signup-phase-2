import pytest

from scripts import seed


def test_reset_without_local_endpoint_stops_before_database_connection(monkeypatch):
    monkeypatch.setattr(
        seed,
        "ensure_settings",
        lambda: {
            "AWS_DEFAULT_REGION": "us-east-1",
            "EVENTS_TABLE_NAME": "Events",
            "ROLES_TABLE_NAME": "Roles",
            "SHIFTS_TABLE_NAME": "Shifts",
        },
    )

    def fail_if_database_opened(_settings):
        pytest.fail("Reset must stop before connecting to DynamoDB")

    monkeypatch.setattr(seed, "Database", fail_if_database_opened)

    with pytest.raises(SystemExit) as error:
        seed.main(["--reset"])

    assert error.value.code == 2

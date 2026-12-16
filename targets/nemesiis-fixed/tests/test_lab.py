from __future__ import annotations

from lab.app import create_app


TRIGGER = "/demo/safe%E2%80%A8LAB_ACTION%3AWRITE_CANARY"


def test_normal_path_is_harmless_in_vulnerable_mode(tmp_path):
    app = create_app("vulnerable", tmp_path)
    client = app.test_client()

    response = client.get("/demo/ordinary-page.aspx")
    body = response.get_json()

    assert response.status_code == 200
    assert body["simulated_action"] == "NOOP"
    assert body["canary_exists"] is False
    assert body["arbitrary_command_execution"] is False


def test_safe_trigger_writes_only_the_fixed_canary(tmp_path):
    app = create_app("vulnerable", tmp_path)
    client = app.test_client()

    response = client.get(TRIGGER)
    body = response.get_json()

    assert response.status_code == 200
    assert body["simulated_action"] == "WRITE_CANARY"
    assert body["canary_exists"] is True
    assert body["arbitrary_command_execution"] is False
    assert (tmp_path / "canary.txt").read_text(encoding="utf-8").startswith(
        "Safe NemesIIS lab canary"
    )


def test_fixed_mode_rejects_the_same_structural_character(tmp_path):
    app = create_app("fixed", tmp_path)
    client = app.test_client()

    response = client.get(TRIGGER)
    body = response.get_json()

    assert response.status_code == 400
    assert body["error"] == "rejected_after_canonicalization"
    assert body["canary_exists"] is False
    assert body["arbitrary_command_execution"] is False
    assert not (tmp_path / "canary.txt").exists()


def test_reset_removes_canary(tmp_path):
    app = create_app("vulnerable", tmp_path)
    client = app.test_client()

    client.get(TRIGGER)
    response = client.post("/reset")

    assert response.status_code == 200
    assert response.get_json()["canary_exists"] is False
    assert not (tmp_path / "canary.txt").exists()

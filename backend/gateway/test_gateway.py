import os
from fastapi.testclient import TestClient
from app import app

client = TestClient(app)


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_device_pair_sync_and_revoke():
    os.environ["AEGIS_PAIRING_TOKEN"] = "pair-secret"
    r = client.post("/api/v1/devices/pair", json={
        "deviceId": "dev-1",
        "deviceName": "iPhone 16",
        "platform": "ios",
        "pairingToken": "pair-secret",
    })
    assert r.status_code == 200

    ev = {
        "eventId": "ev-1",
        "entityType": "ProjectTask",
        "entityId": "task-1",
        "baseVersion": 1,
        "payloadJson": '{"title":"Harden SSH"}',
        "isTombstone": False,
    }
    r2 = client.post("/api/v1/sync/push", json=[ev], headers={"X-Device-Id": "dev-1"})
    assert r2.status_code == 200
    assert r2.json()["count"] == 1

    r3 = client.get("/api/v1/sync/pull?entityType=ProjectTask")
    assert r3.status_code == 200
    assert r3.json()["count"] == 1

    client.post("/api/v1/devices/dev-1/revoke")
    r4 = client.post("/api/v1/sync/push", json=[ev], headers={"X-Device-Id": "dev-1"})
    assert r4.status_code == 401


def test_management_action_allowlist():
    r_ok = client.post("/api/v1/management/action", json={"action": "health_check"})
    assert r_ok.status_code == 200
    r_bad = client.post("/api/v1/management/action", json={"action": "rm_rf_host"})
    assert r_bad.status_code == 403

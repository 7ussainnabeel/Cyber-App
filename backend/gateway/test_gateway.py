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

    r5 = client.post("/api/v1/devices/dev-1/unrevoke")
    assert r5.status_code == 200
    assert r5.json()["status"] == "unrevoked"
    r6 = client.post("/api/v1/sync/push", json=[ev], headers={"X-Device-Id": "dev-1"})
    assert r6.status_code == 200


def test_management_action_allowlist():
    r_ok = client.post("/api/v1/management/action", json={"action": "health_check"})
    assert r_ok.status_code == 200
    r_bad = client.post("/api/v1/management/action", json={"action": "rm_rf_host"})
    assert r_bad.status_code == 403


def test_web_console_and_content_crud():
    r_html = client.get("/")
    assert r_html.status_code == 200
    assert "Aegis SecOps" in r_html.text

    r_create = client.post("/api/v1/content/entity", json={
        "entityType": "ProjectTask",
        "payloadJson": '{"title":"Audit firewall"}'
    })
    assert r_create.status_code == 200
    eid = r_create.json()["entityId"]

    r_overview = client.get("/api/v1/server/overview")
    assert r_overview.status_code == 200
    assert len(r_overview.json()["services"]) >= 10

    r_del = client.delete(f"/api/v1/content/entity/{eid}")
    assert r_del.status_code == 200
    assert r_del.json()["status"] == "tombstoned"

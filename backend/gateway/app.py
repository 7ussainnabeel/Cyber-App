"""
Aegis Unified Platform — Backend Gateway & Scoped Management Service
"""
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional
import os
from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

app = FastAPI(title="Aegis Platform Gateway", version="1.0.0")

# In-memory idempotency & state store (backed by PostgreSQL in production compose)
SEEN_EVENTS: set[str] = set()
ENTITY_STORE: Dict[str, Dict[str, Any]] = {}
DEVICES: Dict[str, Dict[str, Any]] = {}
AUDIT_LOGS: List[Dict[str, Any]] = []

ALLOWLISTED_MANAGEMENT_ACTIONS = {"health_check", "list_profiles", "backup_status"}


class SyncEvent(BaseModel):
    eventId: str
    entityType: str
    entityId: str
    baseVersion: int
    payloadJson: str
    isTombstone: bool = False
    createdAt: Optional[str] = None


class DevicePairRequest(BaseModel):
    deviceId: str
    deviceName: str
    platform: str
    pairingToken: str


class ManagementActionRequest(BaseModel):
    action: str = Field(..., description="Allowlisted action only")
    profile: Optional[str] = None


@app.get("/health")
def health() -> Dict[str, Any]:
    return {
        "status": "ok",
        "version": "1.0.0",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "profiles": ["core", "cybersecurity", "network", "productivity", "collaboration", "ai"],
    }


@app.post("/api/v1/devices/pair")
def pair_device(req: DevicePairRequest) -> Dict[str, Any]:
    expected_token = os.getenv("AEGIS_PAIRING_TOKEN", "")
    if expected_token and req.pairingToken != expected_token:
        raise HTTPException(status_code=403, detail="Invalid pairing token")
    DEVICES[req.deviceId] = {
        "deviceId": req.deviceId,
        "deviceName": req.deviceName,
        "platform": req.platform,
        "revoked": False,
        "pairedAt": datetime.now(timezone.utc).isoformat(),
    }
    AUDIT_LOGS.append({"action": "device_pair", "deviceId": req.deviceId, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "paired", "deviceId": req.deviceId}


@app.post("/api/v1/devices/{device_id}/revoke")
def revoke_device(device_id: str) -> Dict[str, Any]:
    if device_id not in DEVICES:
        raise HTTPException(status_code=404, detail="Device not found")
    DEVICES[device_id]["revoked"] = True
    AUDIT_LOGS.append({"action": "device_revoke", "deviceId": device_id, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "revoked", "deviceId": device_id}


@app.post("/api/v1/sync/push")
def sync_push(events: List[SyncEvent], x_device_id: Optional[str] = Header(default=None)) -> Dict[str, Any]:
    if x_device_id and x_device_id in DEVICES and DEVICES[x_device_id].get("revoked"):
        raise HTTPException(status_code=401, detail="Device has been revoked")

    acked: List[str] = []
    for ev in events:
        if ev.eventId in SEEN_EVENTS:
            acked.append(ev.eventId)
            continue
        SEEN_EVENTS.add(ev.eventId)
        ENTITY_STORE[ev.entityId] = {
            "entityType": ev.entityType,
            "entityId": ev.entityId,
            "version": ev.baseVersion,
            "payloadJson": ev.payloadJson,
            "isTombstone": ev.isTombstone,
            "updatedAt": datetime.now(timezone.utc).isoformat(),
        }
        acked.append(ev.eventId)
    return {"acknowledged": acked, "count": len(acked)}


@app.get("/api/v1/sync/pull")
def sync_pull(entityType: Optional[str] = None) -> Dict[str, Any]:
    items = list(ENTITY_STORE.values())
    if entityType:
        items = [i for i in items if i["entityType"] == entityType]
    return {"items": items, "count": len(items)}


@app.post("/api/v1/management/action")
def management_action(req: ManagementActionRequest) -> Dict[str, Any]:
    if req.action not in ALLOWLISTED_MANAGEMENT_ACTIONS:
        raise HTTPException(status_code=403, detail="Action not in allowlist")
    AUDIT_LOGS.append({"action": f"mgmt:{req.action}", "profile": req.profile, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "executed", "action": req.action, "note": "Scoped management operation (Docker socket isolated)"}

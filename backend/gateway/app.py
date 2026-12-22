"""
Aegis Unified Platform — Backend Gateway & Scoped Management Service
"""
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional
import os
import uuid
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field

app = FastAPI(title="Aegis Platform Gateway", version="1.0.0")
STATIC_DIR = Path(__file__).resolve().parent / "static"

DOCKER_SERVICES = [
    {"service": "aegis-gateway", "profile": "core", "port": f"{os.getenv('AEGIS_GATEWAY_PORT', '8443')} -> 8000", "role": "API Gateway & Sync"},
    {"service": "aegis-postgres", "profile": "core", "port": "5432 (internal)", "role": "Core PostgreSQL DB"},
    {"service": "vaultwarden", "profile": "core", "port": "80 (internal)", "role": "Password Vault"},
    {"service": "twofauth", "profile": "core", "port": "8000 (internal)", "role": "2FA / TOTP"},
    {"service": "authentik-server", "profile": "core", "port": "9000 (internal)", "role": "SSO / OIDC Identity"},
    {"service": "mobsf", "profile": "cybersecurity", "port": "8000 (internal)", "role": "Mobile Security Analysis"},
    {"service": "trivy-server", "profile": "cybersecurity", "port": "4954 (internal)", "role": "Vulnerability / SBOM"},
    {"service": "suricata", "profile": "network", "port": "host network", "role": "IDS / IPS"},
    {"service": "pihole", "profile": "network", "port": "53 / 80 (internal)", "role": "DNS Sinkhole"},
    {"service": "headscale", "profile": "network", "port": "8080 (internal)", "role": "VPN Mesh Control Plane"},
    {"service": "openproject", "profile": "productivity", "port": "8080 (internal)", "role": "Project Management"},
    {"service": "nextcloud", "profile": "productivity", "port": "80 (internal)", "role": "Files & Collaboration"},
    {"service": "mattermost", "profile": "collaboration", "port": "8065 (internal)", "role": "Team Messaging"},
    {"service": "ollama", "profile": "ai", "port": "11434 (internal)", "role": "Local LLM Inference"},
    {"service": "qdrant", "profile": "ai", "port": "6333 (internal)", "role": "Vector RAG Store"},
]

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


class CreateEntityRequest(BaseModel):
    entityType: str
    payloadJson: str


@app.get("/", include_in_schema=False)
def web_console():
    index = STATIC_DIR / "index.html"
    if not index.is_file():
        raise HTTPException(status_code=404, detail="Web console not found")
    return FileResponse(index)


@app.get("/api/v1/server/overview")
def server_overview() -> Dict[str, Any]:
    active_entities = [e for e in ENTITY_STORE.values() if not e.get("isTombstone")]
    return {
        "version": "1.0.0",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "devices": list(DEVICES.values()),
        "entitiesCount": len(active_entities),
        "services": DOCKER_SERVICES,
        "auditLogs": AUDIT_LOGS[-50:][::-1],
    }


@app.post("/api/v1/content/entity")
def create_or_update_entity(req: CreateEntityRequest) -> Dict[str, Any]:
    eid = str(uuid.uuid4())
    ENTITY_STORE[eid] = {
        "entityType": req.entityType,
        "entityId": eid,
        "version": 1,
        "payloadJson": req.payloadJson,
        "isTombstone": False,
        "updatedAt": datetime.now(timezone.utc).isoformat(),
    }
    AUDIT_LOGS.append({"action": "content_create", "entityType": req.entityType, "entityId": eid, "ts": datetime.now(timezone.utc).isoformat()})
    return ENTITY_STORE[eid]


@app.delete("/api/v1/content/entity/{entity_id}")
def tombstone_entity(entity_id: str) -> Dict[str, Any]:
    if entity_id not in ENTITY_STORE:
        raise HTTPException(status_code=404, detail="Entity not found")
    ENTITY_STORE[entity_id]["isTombstone"] = True
    ENTITY_STORE[entity_id]["updatedAt"] = datetime.now(timezone.utc).isoformat()
    AUDIT_LOGS.append({"action": "content_delete", "entityId": entity_id, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "tombstoned", "entityId": entity_id}


@app.get("/health")
def health(
    x_device_id: Optional[str] = Header(default=None),
    x_device_name: Optional[str] = Header(default=None),
    x_device_platform: Optional[str] = Header(default=None),
) -> Dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    if x_device_id:
        if x_device_id not in DEVICES:
            DEVICES[x_device_id] = {
                "deviceId": x_device_id,
                "deviceName": x_device_name or "Mobile Device",
                "platform": x_device_platform or "mobile",
                "paired": False,
                "revoked": False,
                "pairedAt": now,
                "lastSeenAt": now,
            }
        else:
            DEVICES[x_device_id]["lastSeenAt"] = now
            if x_device_name:
                DEVICES[x_device_id]["deviceName"] = x_device_name
    return {
        "status": "ok",
        "version": "1.0.0",
        "timestamp": now,
        "profiles": ["core", "cybersecurity", "network", "productivity", "collaboration", "ai"],
    }


@app.post("/api/v1/devices/pair")
def pair_device(req: DevicePairRequest) -> Dict[str, Any]:
    expected_token = os.getenv("AEGIS_PAIRING_TOKEN", "")
    if expected_token and req.pairingToken != expected_token:
        raise HTTPException(status_code=403, detail="Invalid pairing token")
    now = datetime.now(timezone.utc).isoformat()
    DEVICES[req.deviceId] = {
        "deviceId": req.deviceId,
        "deviceName": req.deviceName,
        "platform": req.platform,
        "paired": True,
        "revoked": False,
        "pairedAt": now,
        "lastSeenAt": now,
    }
    AUDIT_LOGS.append({"action": "device_pair", "deviceId": req.deviceId, "ts": now})
    return {"status": "paired", "deviceId": req.deviceId}


@app.post("/api/v1/devices/{device_id}/revoke")
def revoke_device(device_id: str) -> Dict[str, Any]:
    if device_id not in DEVICES:
        raise HTTPException(status_code=404, detail="Device not found")
    DEVICES[device_id]["revoked"] = True
    AUDIT_LOGS.append({"action": "device_revoke", "deviceId": device_id, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "revoked", "deviceId": device_id}


@app.post("/api/v1/devices/{device_id}/unrevoke")
def unrevoke_device(device_id: str) -> Dict[str, Any]:
    if device_id not in DEVICES:
        raise HTTPException(status_code=404, detail="Device not found")
    DEVICES[device_id]["revoked"] = False
    AUDIT_LOGS.append({"action": "device_unrevoke", "deviceId": device_id, "ts": datetime.now(timezone.utc).isoformat()})
    return {"status": "unrevoked", "deviceId": device_id}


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

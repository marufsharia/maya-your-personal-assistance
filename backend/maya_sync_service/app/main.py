from fastapi import FastAPI, HTTPException, Depends, Header
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Optional
from datetime import datetime
import uuid

app = FastAPI(title="Maya Sync Service", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class SyncItem(BaseModel):
    id: str
    content: str
    type: str
    category: str
    created_at: str
    updated_at: str
    is_deleted: bool = False
    metadata: dict = {}


class SyncPushRequest(BaseModel):
    changes: List[SyncItem]
    timestamp: str


class SyncPushResponse(BaseModel):
    success: bool
    synced_count: int
    message: str = ""


class SyncPullRequest(BaseModel):
    since: str


class SyncPullResponse(BaseModel):
    changes: List[SyncItem]
    timestamp: str
    device_id: str


class PullRequest(BaseModel):
    since: str


async def verify_api_key(x_api_key: Optional[str] = Header(None)):
    if not x_api_key:
        raise HTTPException(status_code=401, detail="API key required")
    return x_api_key


async def get_device_id(x_device_id: Optional[str] = Header(None)):
    if not x_device_id:
        raise HTTPException(status_code=400, detail="Device ID required")
    return x_device_id


_device_store = {}


@app.post("/api/sync/push", response_model=SyncPushResponse)
async def push_changes(
    request: SyncPushRequest,
    api_key: str = Depends(verify_api_key),
    device_id: str = Depends(get_device_id),
):
    synced_count = 0

    for item in request.changes:
        if item.id not in _device_store:
            _device_store[item.id] = item
            synced_count += 1
        else:
            existing = _device_store[item.id]
            if datetime.fromisoformat(item.updated_at) > datetime.fromisoformat(existing.updated_at):
                _device_store[item.id] = item
                synced_count += 1

    return SyncPushResponse(
        success=True,
        synced_count=synced_count,
        message=f"Synced {synced_count} items",
    )


@app.post("/api/sync/pull", response_model=SyncPullResponse)
async def pull_changes(
    request: PullRequest,
    api_key: str = Depends(verify_api_key),
    device_id: str = Depends(get_device_id),
):
    since_dt = datetime.fromisoformat(request.since)

    changes = []
    for item in _device_store.values():
        item_dt = datetime.fromisoformat(item.updated_at)
        if item_dt > since_dt:
            changes.append(item)

    return SyncPullResponse(
        changes=changes,
        timestamp=datetime.now().iso8601String(),
        device_id=device_id,
    )


@app.get("/api/sync/status")
async def sync_status(
    api_key: str = Depends(verify_api_key),
    device_id: str = Depends(get_device_id),
):
    return {
        "total_items": len(_device_store),
        "device_id": device_id,
        "status": "online",
    }


@app.post("/api/sync/resolve")
async def resolve_conflict(
    item_id: str,
    resolution: str,
    api_key: str = Depends(verify_api_key),
):
    if item_id not in _device_store:
        raise HTTPException(status_code=404, detail="Item not found")

    return {"success": True, "item_id": item_id, "resolution": resolution}


@app.delete("/api/sync/clear")
async def clear_sync_data(
    api_key: str = Depends(verify_api_key),
    device_id: str = Depends(get_device_id),
):
    _device_store.clear()
    return {"success": True, "message": "All sync data cleared"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8001)
from fastapi import APIRouter, WebSocket, WebSocketDisconnect

router = APIRouter(tags=["ws"])


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket) -> None:
    await websocket.accept()
    await websocket.send_json({"event": "connected", "service": "maya_ai_service"})

    try:
        while True:
            message = await websocket.receive_text()
            await websocket.send_json({"event": "echo", "message": message})
    except WebSocketDisconnect:
        return

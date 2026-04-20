import asyncio
import json

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.services.providers.factory import get_ai_provider

router = APIRouter(tags=['stream'])


@router.websocket('/ws/ai')
async def ai_stream(websocket: WebSocket) -> None:
    await websocket.accept()
    provider = get_ai_provider()

    try:
        while True:
            raw_message = await websocket.receive_text()
            payload = json.loads(raw_message)
            operation = payload.get('operation', 'rewrite')
            text = payload.get('text', '')
            tone = payload.get('tone', 'improve')
            source_language = payload.get('source_language', 'auto')
            target_language = payload.get('target_language', 'en')

            if operation == 'rewrite':
                result = provider.rewrite(text, tone)
            elif operation == 'summarize':
                result = provider.summarize(text)
            elif operation == 'translate':
                result = provider.translate(text, source_language, target_language)
            else:
                result = 'Unsupported AI streaming operation.'

            chunks = result.split(' ')
            for index, chunk in enumerate(chunks):
                await websocket.send_json({'event': 'chunk', 'data': chunk + (' ' if index < len(chunks) - 1 else '')})
                await asyncio.sleep(0.02)

            await websocket.send_json({'event': 'done'})
    except WebSocketDisconnect:
        return

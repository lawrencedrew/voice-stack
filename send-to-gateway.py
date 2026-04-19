#!/usr/bin/env python3
"""
send-to-gateway.py - Send a message to OpenClaw gateway and get response
Usage: python3 send-to-gateway.py "your message here"
"""

import sys
import json
import asyncio
import websockets

import os
GATEWAY_URL = "ws://127.0.0.1:18789"
GATEWAY_TOKEN = os.environ.get("GATEWAY_TOKEN", "")

async def send_message(message):
    uri = f"{GATEWAY_URL}/ws/chat"
    headers = {"Authorization": f"Bearer {GATEWAY_TOKEN}"}
    
    try:
        async with websockets.connect(uri, additional_headers=headers) as ws:
            # Send the message
            await ws.send(json.dumps({
                "type": "message",
                "content": message,
                "session": "agent:main:webchat"
            }))
            
            # Collect response chunks
            response_text = ""
            async for msg in ws:
                data = json.loads(msg)
                if data.get("type") == "chunk":
                    response_text += data.get("content", "")
                elif data.get("type") == "done":
                    break
                elif data.get("type") == "error":
                    return f"Error: {data.get('message', 'Unknown error')}"
            
            return response_text.strip() if response_text else None
    except Exception as e:
        return f"Connection error: {e}"

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: send-to-gateway.py 'message'")
        sys.exit(1)
    
    message = " ".join(sys.argv[1:])
    result = asyncio.run(send_message(message))
    if result:
        print(result)

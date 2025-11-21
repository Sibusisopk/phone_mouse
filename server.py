import asyncio
import json
import secrets
import argparse
from websockets import serve, WebSocketServerProtocol
from urllib.parse import urlparse, parse_qs
from pynput.mouse import Controller as MouseController, Button
from pynput.keyboard import Controller as KeyboardController, Key
import time
import math

MOUSE = MouseController()
KB = KeyboardController()

# simple smoothing state
SMOOTH_ALPHA = 0.6
last_dx = 0.0
last_dy = 0.0

def accel(dx, dy):
    # small acceleration curve for natural feel
    factor = 1.0 + min(3.0, math.hypot(dx, dy) / 6.0)
    return dx * factor, dy * factor

async def handle_ws(ws: WebSocketServerProtocol, path):
    global last_dx, last_dy
    # validate token from query param
    qs = parse_qs(urlparse(str(ws.path)).query)
    token = qs.get('token', [None])[0]
    if token != server_state['token']:
        await ws.send(json.dumps({'error':'invalid token'}))
        await ws.close()
        return
    print(f"[{time.strftime('%H:%M:%S')}] Client connected from {ws.remote_address}")
    try:
        async for msg in ws:
            try:
                obj = json.loads(msg)
            except Exception as e:
                print('bad json', e)
                continue
            mtype = obj.get('type')
            if mtype == 'pointer_move':
                dx = float(obj.get('dx', 0.0))
                dy = float(obj.get('dy', 0.0))
                # smoothing
                last_dx = SMOOTH_ALPHA * dx + (1 - SMOOTH_ALPHA) * last_dx
                last_dy = SMOOTH_ALPHA * dy + (1 - SMOOTH_ALPHA) * last_dy
                # acceleration
                adx, ady = accel(last_dx, last_dy)
                # move mouse relatively
                try:
                    MOUSE.move(adx, ady)
                except Exception as e:
                    print('mouse move error', e)
            elif mtype == 'click':
                btn = obj.get('button', 'left')
                action = obj.get('action', 'down')
                button = Button.left if btn == 'left' else Button.right
                if action == 'down':
                    MOUSE.press(button)
                else:
                    MOUSE.release(button)
            elif mtype == 'scroll':
                # pynput scroll: vertical then horizontal
                dy = int(obj.get('dy', 0))
                dx = int(obj.get('dx', 0))
                try:
                    MOUSE.scroll(dx, dy)
                except Exception as e:
                    print('scroll err', e)
            elif mtype == 'keyboard':
                keys = obj.get('keys', [])
                action = obj.get('action', 'down')
                for k in keys:
                    # handle simple keys; extend mapping if needed
                    if len(k) == 1:
                        if action == 'down':
                            KB.press(k)
                        else:
                            KB.release(k)
                    else:
                        # try mapping special keys like 'enter'
                        kk = getattr(Key, k, None)
                        if kk:
                            if action == 'down':
                                KB.press(kk)
                            else:
                                KB.release(kk)
            elif mtype == 'heartbeat':
                # optional: reply with pong
                await ws.send(json.dumps({'type':'pong','t':time.time()}))
            else:
                # unknown type - ignore or log
                pass
    except Exception as e:
        print('client disconnected', e)
    finally:
        print(f"[{time.strftime('%H:%M:%S')}] Client disconnected")

server_state = {'token': secrets.token_hex(3)}  # 6 hex chars

async def main(host, port):
    print("=== Phone Mouse Server ===")
    print(f"Bind: {host}:{port}")
    print(f"Pairing token: {server_state['token']}")
    print("Client connect URI example: ws://{host}:{port}/?token=" + server_state['token'])
    async with serve(handle_ws, host, port):
        await asyncio.Future()  # run forever

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--host', default='0.0.0.0')
    parser.add_argument('--port', default=8765, type=int)
    args = parser.parse_args()
    try:
        asyncio.run(main(args.host, args.port))
    except KeyboardInterrupt:
        print('stopped')

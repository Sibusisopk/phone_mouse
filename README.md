📱🖱️ Phone Mouse — Control Your Computer Using Your Phone

A Flutter + Python project

Phone Mouse is a custom-built wireless trackpad, keyboard, and remote click controller that lets you control your computer using your smartphone over Wi-Fi.
It works using a Flutter mobile app and a Python WebSocket server running on your PC.

This project demonstrates:

Real-time gesture tracking

WebSocket communication

JSON-based input protocol

OS-level mouse & keyboard control

Cross-platform Flutter UI

Simple authentication (token-based)

🚀 Features
📌 Mouse Movement

Drag on the phone screen to move mouse pointer

Smooth delta-based movement (pointer_move)

📌 Clicks

Tap = left click

Double tap = double click

Long press or secondary tap = right click

📌 Scrolling

Two-finger drag = smooth scroll

Buttons for “Scroll Up” / “Scroll Down”

📌 Keyboard Input

Type inside the text box and send real keystrokes

Supports special keys like Enter

📌 Heartbeat System

Phone pings the PC every 2 seconds

Server drops dead connections safely

📌 Secure Access

You cannot connect without the correct token

Prevents random devices on your Wi-Fi from controlling your PC

🧠 How It Works (Architecture)
   [Flutter App]                                [Python Server]
---------------------------------------------------------------------------
Gesture Input (drag, tap, scroll)   →   JSON Message (pointer_move, click, etc)

User Text Input                     →   JSON keyboard events

Heartbeat Timer (every 2s)          →   "heartbeat" JSON

WebSocketChannel                    →   WebSocket (ws://IP:8765/?token=XXXX)

                                     →   Python receives JSON
                                     →   Parses message type
                                     →   Executes mouse/keyboard actions

🎯 Communication Protocol

All communication happens through JSON over WebSockets.

Example messages:

{ "type": "pointer_move", "dx": 12.3, "dy": -4.2, "timestamp": 1700000000 }

{ "type": "click", "button": "left", "action": "down", "timestamp": 1700000000 }

{ "type": "scroll", "dx": 0, "dy": -120, "timestamp": 1700000000 }

{ "type": "keyboard", "keys": ["a"], "action": "down", "timestamp": 1700000000 }

📱 Flutter App (Mobile Client)

The Flutter app handles:

UI (trackpad area, buttons, scroll, input)

Gestures (drag, tap, double tap, long press, pan, scale)

Converting gestures → JSON messages

Maintaining WebSocket connection

Sending heartbeat messages

Sensitivity slider

Token + Host configuration

Technologies used:

Flutter (Dart)

web_socket_channel

GestureDetector

The complete app code is located in:

lib/main.dart

🖥️ Python Server (Desktop Side)

The Python backend:

Accepts WebSocket connections

Checks token before allowing control

Receives JSON messages

Maps them to OS actions:

Mouse movement using pynput

Clicks

Scroll

Keyboard events

Sends back optional messages (status)

Closes connection on heartbeat timeout

Technologies used:

websockets

asyncio

json

pynput

Server file typically:

server.py

📦 Installation & Setup
✔️ 1. Install Python dependencies
pip install websockets pynput

✔️ 2. Run the Python server
python server.py


It will show something like:

Server running on ws://192.168.0.100:8765
Token: 123456


Keep this window open.

✔️ 3. Install the Flutter app on your phone

Run:

flutter pub get
flutter run


Or build an APK.

✔️ 4. Connect phone → PC

In the app:

Enter your PC IP: 192.168.x.x:8765

Enter the token shown by the Python server

Tap Connect

If everything is correct → it should say Connected.

🧪 Testing

Try:

Dragging your finger → cursor moves

Tapping → clicks

Two-finger drag → scroll

Typing in the text field → letters appear on the PC

Heartbeat keeps the connection alive

🔐 Security Notes

Only devices with the correct token can control your PC

Server only accepts WebSocket connections from your local network

You can rotate tokens anytime

You can add optional IP whitelisting

📌 Future Improvements (Ideas)

Encrypted WebSocket (wss://)

Custom themes

Add touch-to-click threshold settings

Add gesture shortcuts (3-finger swipe, etc.)

File transfer

Windows/Linux/Mac tray icon app

🙌 Credits

Built by Sibusiso.
Project goal: learn Flutter, networking, and Python automation — while creating something genuinely useful.
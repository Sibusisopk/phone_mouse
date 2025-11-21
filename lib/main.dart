// lib/main.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() => runApp(PhoneMouseApp());

class PhoneMouseApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phone Mouse',
      theme: ThemeData.dark(),
      home: HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _hostController =
  TextEditingController(text: '192.168.0.100:8765');
  final TextEditingController _tokenController = TextEditingController();
  WebSocketChannel? _channel;
  bool connected = false;
  double _sensitivity = 1.0;
  Timer? _heartbeatTimer;

  Offset? _lastPanPos;
  bool _isScrolling = false;
  Offset? _lastScrollPos;

  // ---- Connection / lifecycle ----
  Future<void> connect() async {
    final target = _hostController.text.trim();
    final token = _tokenController.text.trim();
    if (target.isEmpty) return;
    final uri = Uri.parse('ws://$target/?token=$token');
    try {
      // Use IOWebSocketChannel to avoid browser limitations
      final socket = await WebSocket.connect(uri.toString());
      _channel = IOWebSocketChannel(socket);
      setState(() => connected = true);

      // start heartbeat every 2s
      _heartbeatTimer?.cancel();
      _heartbeatTimer =
          Timer.periodic(Duration(seconds: 2), (_) => _sendHeartbeat());

      _channel!.stream.listen((message) {
        // optional: handle server messages if any
        // print('server -> $message');
      }, onError: (e) {
        // print('ws error $e');
        disconnect();
      }, onDone: () {
        disconnect();
      });
    } catch (e) {
      disconnect();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Connect error: $e')));
    }
  }

  void disconnect() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    setState(() => connected = false);
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _hostController.dispose();
    _tokenController.dispose();
    disconnect();
    super.dispose();
  }

  // ---- Low-level send function ----
  void _sendJson(Map<String, dynamic> payload) {
    if (!connected) return;
    try {
      _channel!.sink.add(jsonEncode(payload));
    } catch (e) {
      // ignore send errors, but you can log
      // print('send error: $e');
    }
  }

  // ---- Protocol message helpers ----
  void _sendPointerMove(double dx, double dy) {
    final scaledDx = dx * _sensitivity;
    final scaledDy = dy * _sensitivity;
    _sendJson({
      'type': 'pointer_move',
      'dx': scaledDx,
      'dy': scaledDy,
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  void _sendPointerAbs(double xNorm, double yNorm) {
    _sendJson({
      'type': 'pointer_abs',
      'x': xNorm,
      'y': yNorm,
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  void _sendClick(String button, String action) {
    _sendJson({
      'type': 'click',
      'button': button,
      'action': action,
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  void _sendScroll(double dx, double dy) {
    _sendJson({
      'type': 'scroll',
      'dx': dx,
      'dy': dy,
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  void _sendKeyboard(List<String> keys, String action) {
    _sendJson({
      'type': 'keyboard',
      'keys': keys,
      'action': action,
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  void _sendHeartbeat() {
    _sendJson({
      'type': 'heartbeat',
      'timestamp': DateTime.now().millisecondsSinceEpoch
    });
  }

  // ---- UI / Gesture handling ----
  @override
  Widget build(BuildContext context) {
    final connWidget = connected
        ? Row(children: [
      Icon(Icons.check_circle, color: Colors.green),
      SizedBox(width: 8),
      Text('Connected', style: TextStyle(fontSize: 16)),
      Spacer(),
      ElevatedButton(onPressed: disconnect, child: Text('Disconnect')),
    ])
        : Row(children: [
      Icon(Icons.cloud_off, color: Colors.red),
      SizedBox(width: 8),
      Text('Disconnected', style: TextStyle(fontSize: 16)),
      Spacer(),
      ElevatedButton(onPressed: connect, child: Text('Connect')),
    ]);

    return Scaffold(
      appBar: AppBar(title: Text('Phone Mouse')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            connWidget,
            SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _hostController,
                  decoration: InputDecoration(labelText: 'PC host (ip:port)'),
                ),
              ),
              SizedBox(width: 8),
              Container(
                width: 120,
                child: TextField(
                  controller: _tokenController,
                  decoration: InputDecoration(labelText: 'token'),
                ),
              )
            ]),
            SizedBox(height: 12),
            Text('Sensitivity: ${_sensitivity.toStringAsFixed(2)}'),
            Slider(
              value: _sensitivity,
              min: 0.2,
              max: 3.0,
              onChanged: (v) => setState(() => _sensitivity = v),
            ),
            SizedBox(height: 12),
            Expanded(
              child: GestureDetector(
                // primary pointer movement (trackpad)
                onPanStart: (details) {
                  _lastPanPos = details.localPosition;
                },
                onPanUpdate: (details) {
                  final current = details.localPosition;
                  if (_lastPanPos != null) {
                    final dx = current.dx - _lastPanPos!.dx;
                    final dy = current.dy - _lastPanPos!.dy;
                    _sendPointerMove(dx, dy);
                  }
                  _lastPanPos = current;
                },
                onPanEnd: (details) {
                  _lastPanPos = null;
                },

                // two-finger scroll emulation: use secondary pointer area (simple approach)
                onScaleStart: (details) {
                  if (details.pointerCount == 2) {
                    _isScrolling = true;
                    _lastScrollPos = details.focalPoint;
                  }
                },
                onScaleUpdate: (details) {
                  if (_isScrolling && _lastScrollPos != null) {
                    final dy = details.focalPoint.dy - _lastScrollPos!.dy;
                    // invert dy to match typical scroll direction
                    _sendScroll(0, (dy * 1.0).roundToDouble());
                    _lastScrollPos = details.focalPoint;
                  }
                },
                onScaleEnd: (details) {
                  _isScrolling = false;
                  _lastScrollPos = null;
                },

                onTapUp: (details) {
                  // single tap == left click
                  _sendClick('left', 'down');
                  _sendClick('left', 'up');
                },
                onDoubleTap: () {
                  // double click
                  _sendClick('left', 'down');
                  _sendClick('left', 'up');
                  Future.delayed(Duration(milliseconds: 100), () {
                    _sendClick('left', 'down');
                    _sendClick('left', 'up');
                  });
                },
                onSecondaryTap: () {
                  // long press or secondary tap -> right click
                  _sendClick('right', 'down');
                  _sendClick('right', 'up');
                },
                child: Container(
                  color: Colors.grey[850],
                  child: Center(
                    child: Text(
                      'Trackpad\n\nDrag to move cursor\nTap = left click\nTwo-finger drag = scroll',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    _sendScroll(0, -120);
                  },
                  child: Text('Scroll Up'),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    _sendScroll(0, 120);
                  },
                  child: Text('Scroll Down'),
                ),
              )
            ]),
            SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    _sendClick('left', 'down');
                    _sendClick('left', 'up');
                  },
                  child: Text('Left Click'),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    _sendClick('right', 'down');
                    _sendClick('right', 'up');
                  },
                  child: Text('Right Click'),
                ),
              ),
            ]),
            SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(labelText: 'Type text -> Send'),
                  onSubmitted: (text) {
                    if (text.trim().isEmpty) return;
                    // send one key per char (simple)
                    for (var ch in text.characters) {
                      _sendKeyboard([ch], 'down');
                      _sendKeyboard([ch], 'up');
                    }
                  },
                ),
              ),
              SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  // send Enter key example
                  _sendKeyboard(['enter'], 'down');
                  _sendKeyboard(['enter'], 'up');
                },
                child: Text('Enter'),
              )
            ]),
          ],
        ),
      ),
    );
  }
}

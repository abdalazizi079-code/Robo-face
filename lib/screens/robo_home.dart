import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/robot_state.dart';
import '../services/assistant_service.dart';
import '../services/ble_robot_service.dart';
import '../services/local_memory.dart';
import '../services/voice_service.dart';
import '../widgets/robot_eyes.dart';
import '../command_router.dart';
import '../phone_actions.dart';

class RoboHome extends StatefulWidget {
  const RoboHome({super.key});

  @override
  State<RoboHome> createState() => _RoboHomeState();
}

class _RoboHomeState extends State<RoboHome> {
  final _assistant = AssistantService();
  final _voice = VoiceService();
  final _memory = LocalMemory();
  final _ble = BleRobotService();
  StreamSubscription<String>? _bleStatusSub;
  StreamSubscription<Map<String, dynamic>>? _bleEventSub;
  String _bleStatus = 'ESP32 not connected';
  int _panAngle = 90;
  int _tiltAngle = 90;
  final _input = TextEditingController();
  FaceEmotion _emotion = FaceEmotion.neutral;
  RobotScreen _screen = RobotScreen.face;
  String _status = 'Tap the microphone to talk';
  String _lastText = '';
  String _name = '';
  bool _busy = false;
  bool _sleeping = false;
  bool _voiceEnabled = true;
  Timer? _idleTimer;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadMemory();
    _resetIdle();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _voice.initialize();
    _bleStatusSub = _ble.status.listen((value) {
      if (mounted) setState(() => _bleStatus = value);
    });
    _bleEventSub = _ble.events.listen(_handleBleEvent);
    _wakeLoop();
  }

  Future<void> _connectBle() async {
    try {
      await Permission.bluetoothScan.request();
      await Permission.bluetoothConnect.request();
      await _ble.connect();
      if (mounted) setState(() => _bleStatus = 'Connected to Robo-Face');
    } catch (e) {
      if (mounted) setState(() => _bleStatus = 'BLE: $e');
    }
  }

  Future<void> _movePan(int delta) async {
    _wake();
    _panAngle = (_panAngle + delta).clamp(25, 155).toInt();
    try { await _ble.pan(_panAngle); } catch (e) {
      if (mounted) setState(() => _bleStatus = 'Movement error: $e');
    }
  }

  Future<void> _moveTilt(int delta) async {
    _wake();
    _tiltAngle = (_tiltAngle + delta).clamp(35, 145).toInt();
    try { await _ble.tilt(_tiltAngle); } catch (e) {
      if (mounted) setState(() => _bleStatus = 'Movement error: $e');
    }
  }

  void _handleBleEvent(Map<String, dynamic> event) {
    if (!mounted || event['event'] != 'ir') return;
    final key = event['key']?.toString();
    switch (key) {
      case 'left': _movePan(-10); break;
      case 'right': _movePan(10); break;
      case 'up': _moveTilt(-10); break;
      case 'down': _moveTilt(10); break;
      case 'ok': _wake(); break;
      case '1': setState(() => _screen = RobotScreen.face); break;
      case '2': setState(() => _screen = RobotScreen.clock); break;
      case '3': setState(() => _screen = RobotScreen.camera); break;
      case '4': setState(() => _screen = RobotScreen.weather); break;
      case 'mute': setState(() => _voiceEnabled = !_voiceEnabled); break;
    }
  }

  Future<void> _loadMemory() async {
    final name = await _memory.getName();
    if (mounted) setState(() => _name = name);
  }

  void _resetIdle() {
    _idleTimer?.cancel();
    if (_sleeping) setState(() => _sleeping = false);
    _idleTimer = Timer(const Duration(minutes: 2), () {
      if (mounted && !_busy) {
        setState(() {
          _sleeping = true;
          _emotion = FaceEmotion.sleepy;
          _status = 'Sleeping';
        });
      }
    });
  }

  void _wake() {
    _resetIdle();
    setState(() {
      _sleeping = false;
      _emotion = FaceEmotion.neutral;
      _status = 'I am awake';
    });
  }

  bool _wakeOn = true;
  bool _loopRunning = false;

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  static const _wakeWords = ['روبوت', 'رووبو', 'روبو', 'robot', 'robo'];

  Future<void> _wakeLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    while (mounted && _wakeOn) {
      final st = WidgetsBinding.instance.lifecycleState;
      if (_busy || (st != null && st != AppLifecycleState.resumed)) {
        await Future<void>.delayed(const Duration(seconds: 1));
        continue;
      }
      String? heard;
      try {
        heard = await _voice.listenQuick(localeId: 'ar-SA', seconds: 6);
      } catch (_) {}
      if (!mounted) break;
      if (heard == null || heard.trim().isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        continue;
      }
      final h = _norm(heard);
      var at = -1;
      var len = 0;
      for (final w in _wakeWords) {
        final i = h.indexOf(w);
        if (i >= 0 && (at < 0 || i < at)) {
          at = i;
          len = w.length;
        }
      }
      if (at < 0) continue;
      _wake();
      var cmd = heard.substring(at + len).trim();
      if (cmd.isEmpty) {
        setState(() {
          _emotion = FaceEmotion.surprised;
          _status = 'أسمعك';
        });
        String? second;
        try {
          second = await _voice.listenQuick(localeId: 'ar-SA', seconds: 8);
        } catch (_) {}
        cmd = (second ?? '').trim();
        if (mounted) setState(() => _status = 'سمعت: $cmd');
      }
      if (!mounted) break;
      if (cmd.isNotEmpty) {
        await _handleText(cmd);
      } else {
        setState(() => _emotion = FaceEmotion.neutral);
      }
    }
    _loopRunning = false;
  }

  Future<void> _listen() async {
    _wake();
    if (_busy) return;
    setState(() {
      _busy = true;
      _emotion = FaceEmotion.listening;
      _status = 'Listening…';
    });
    try {
      // Speech locale is configurable; Arabic is the default for this starter.
      final recognized = await _voice.listen(localeId: 'ar-SA');
      if (recognized == null || recognized.trim().isEmpty) {
        if (mounted) setState(() => _status = 'I did not hear anything');
        return;
      }
      await _handleText(recognized);
    } catch (e) {
      if (mounted) setState(() => _status = 'Voice error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (!_sleeping) _emotion = FaceEmotion.neutral;
        });
        _resetIdle();
      }
    }
  }

  Future<void> _sendTyped() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    _wake();
    await _handleText(text);
  }

  Future<void> _handleText(String text) async {
    setState(() {
      _lastText = text;
      _status = 'Thinking…';
      _emotion = FaceEmotion.thinking;
      _busy = true;
    });

    final phoneMsg = await PhoneActions.tryHandle(text);
    if (phoneMsg != null) {
      if (!mounted) return;
      setState(() {
        _status = phoneMsg;
        _emotion = FaceEmotion.happy;
        _busy = false;
      });
      return;
    }

    final action = CommandRouter.parse(text);
    if (action != RoboAction.unknown) {
      String msg;
      try {
        msg = await CommandRouter.run(action);
      } catch (e) {
        msg = 'تعذر تنفيذ الأمر';
      }
      if (!mounted) return;
      setState(() {
        _status = msg;
        _emotion = FaceEmotion.happy;
        _busy = false;
      });
      return;
    }

    final command = text.toLowerCase();
    final moods = <String, FaceEmotion>{
      'سعيد': FaceEmotion.happy,
      'فرحان': FaceEmotion.happy,
      'happy': FaceEmotion.happy,
      'حزين': FaceEmotion.sad,
      'sad': FaceEmotion.sad,
      'غاضب': FaceEmotion.angry,
      'angry': FaceEmotion.angry,
      'متفاجئ': FaceEmotion.surprised,
      'مندهش': FaceEmotion.surprised,
      'surprised': FaceEmotion.surprised,
      'نعسان': FaceEmotion.sleepy,
      'sleepy': FaceEmotion.sleepy,
      'غمزة': FaceEmotion.wink,
      'wink': FaceEmotion.wink,
    };
    for (final e in moods.entries) {
      if (command.contains(e.key)) {
        setState(() {
          _emotion = e.value;
          _status = e.key;
          _busy = false;
        });
        return;
      }
    }
    if (command.contains('show the time') || command.contains('الوقت') ||
        command.contains('الساعة')) {
      setState(() {
        _screen = RobotScreen.clock;
        _status = 'Here is the time';
        _emotion = FaceEmotion.happy;
        _busy = false;
      });
      return;
    }
    if (command.contains('show camera') || command.contains('الكاميرا')) {
      setState(() {
        _screen = RobotScreen.camera;
        _status = 'Camera screen';
        _busy = false;
      });
      return;
    }
    if (command.contains('show weather') || command.contains('الطقس')) {
      setState(() {
        _screen = RobotScreen.weather;
        _status = 'Weather screen';
        _busy = false;
      });
      return;
    }
    if (command.contains('go to sleep') || command.contains('نام')) {
      setState(() {
        _sleeping = true;
        _emotion = FaceEmotion.sleepy;
        _status = 'Good night';
        _busy = false;
      });
      return;
    }
    if (command.contains('turn left') || command.contains('يسار')) {
      await _movePan(-15);
      if (mounted) setState(() { _emotion = FaceEmotion.happy; _status = 'Turning left'; _busy = false; });
      return;
    }
    if (command.contains('turn right') || command.contains('يمين')) {
      await _movePan(15);
      if (mounted) setState(() { _emotion = FaceEmotion.happy; _status = 'Turning right'; _busy = false; });
      return;
    }

    try {
      final reply = await _assistant.ask(text, userName: _name);
      if (!mounted) return;
      setState(() {
        _emotion = reply.emotion;
        _status = reply.text;
        _busy = false;
      });
      if (_voiceEnabled && reply.text.isNotEmpty) {
        final arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(reply.text);
        await _voice.speak(reply.text, arabic: arabic);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _emotion = FaceEmotion.sad;
          _status = 'I cannot reach my AI server. Check the endpoint.';
          _busy = false;
        });
      }
    }
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: _name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('What should I call you?'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (result != null) {
      await _memory.setName(result);
      setState(() => _name = result.trim());
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _clockTimer?.cancel();
    _input.dispose();
    _assistant.dispose();
    _voice.stop();
    _bleStatusSub?.cancel();
    _bleEventSub?.cancel();
    _ble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _wake,
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: _mainScreen()),
              Positioned(
                top: 8, left: 12, right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('ROBO-FACE', style: TextStyle(
                      color: const Color(0xFF39FF72).withOpacity(0.65),
                      letterSpacing: 3, fontSize: 11, fontWeight: FontWeight.bold,
                    )),
                    Row(children: [
                      IconButton(
                        tooltip: _bleStatus.contains('Connected') ? 'ESP32 connected' : 'Connect ESP32 by Bluetooth',
                        onPressed: _connectBle,
                        icon: Icon(Icons.bluetooth, color: _bleStatus.contains('Connected') ? const Color(0xFF39FF72) : Colors.white54),
                      ),
                      IconButton(
                        tooltip: 'Profile',
                        onPressed: _editName,
                        icon: const Icon(Icons.person_outline, color: Colors.white54),
                      ),
                      IconButton(
                        tooltip: 'Voice on/off',
                        onPressed: () => setState(() => _voiceEnabled = !_voiceEnabled),
                        icon: Icon(_voiceEnabled ? Icons.volume_up : Icons.volume_off,
                            color: Colors.white54),
                      ),
                    ]),
                  ],
                ),
              ),
              Positioned(
                left: 12, right: 12, bottom: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_status, maxLines: 2, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    Text(_bleStatus, maxLines: 1, textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white30, fontSize: 10)),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      IconButton(onPressed: _ble.isConnected ? () => _movePan(-10) : null, icon: const Icon(Icons.chevron_left, color: Color(0xFF39FF72))),
                      IconButton(onPressed: _ble.isConnected ? () => _moveTilt(-10) : null, icon: const Icon(Icons.keyboard_arrow_up, color: Color(0xFF39FF72))),
                      IconButton(onPressed: _ble.isConnected ? () async { _panAngle = 90; _tiltAngle = 90; await _ble.home(); } : null, icon: const Icon(Icons.center_focus_strong, color: Colors.white70)),
                      IconButton(onPressed: _ble.isConnected ? () => _moveTilt(10) : null, icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF39FF72))),
                      IconButton(onPressed: _ble.isConnected ? () => _movePan(10) : null, icon: const Icon(Icons.chevron_right, color: Color(0xFF39FF72))),
                    ]),
                    const SizedBox(height: 3),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Talk or type…',
                            hintStyle: const TextStyle(color: Colors.white30),
                            filled: true,
                            fillColor: Colors.white10,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                          ),
                          onSubmitted: (_) => _sendTyped(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _busy ? null : _listen,
                        icon: Icon(_busy ? Icons.hourglass_top : Icons.mic),
                      ),
                      IconButton(
                        onPressed: _sendTyped,
                        icon: const Icon(Icons.send, color: Color(0xFF39FF72)),
                      ),
                    ]),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: RobotScreen.values.map((screen) {
                        return TextButton(
                          onPressed: () {
                            _wake();
                            setState(() => _screen = screen);
                          },
                          child: Text(screen.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              color: _screen == screen ? const Color(0xFF39FF72) : Colors.white30,
                            )),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mainScreen() {
    switch (_screen) {
      case RobotScreen.face:
        return RobotEyes(
          emotion: _emotion,
          sleeping: _sleeping,
          gaze: _emotion == FaceEmotion.thinking ? const Offset(0.7, 0) : Offset.zero,
        );
      case RobotScreen.clock:
        return Center(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(DateFormat('HH:mm').format(_now),
              style: const TextStyle(fontSize: 82, fontWeight: FontWeight.w200, color: Color(0xFF39FF72))),
            Text(DateFormat('EEEE, d MMMM yyyy').format(_now),
              style: const TextStyle(fontSize: 19, color: Colors.white70)),
          ],
        ));
      case RobotScreen.camera:
        return const Center(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt_outlined, size: 64, color: Color(0xFF39FF72)),
            SizedBox(height: 12),
            Text('Camera module is added in Stage 4', style: TextStyle(color: Colors.white70)),
          ],
        ));
      case RobotScreen.weather:
        return const Center(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_outlined, size: 64, color: Color(0xFF39FF72)),
            SizedBox(height: 12),
            Text('Weather provider not configured yet', style: TextStyle(color: Colors.white70)),
          ],
        ));
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleRobotService {
  static final Guid serviceUuid = Guid('7b6e0001-7a5b-4d3c-9e21-6a8f0b120001');
  static final Guid commandUuid = Guid('7b6e0002-7a5b-4d3c-9e21-6a8f0b120001');
  static const String deviceName = 'ROBO-FACE-ESP32';

  BluetoothDevice? _device;
  BluetoothCharacteristic? _command;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<int>>? _notifySub;
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _status = StreamController<String>.broadcast();

  Stream<Map<String, dynamic>> get events => _events.stream;
  Stream<String> get status => _status.stream;
  bool get isConnected => _device != null && _command != null;

  Future<void> connect() async {
    _status.add('Searching for $deviceName…');
    if (await FlutterBluePlus.isSupported == false) {
      throw Exception('This phone does not support Bluetooth LE');
    }
    await FlutterBluePlus.stopScan();
    final completer = Completer<BluetoothDevice>();
    late StreamSubscription<List<ScanResult>> sub;
    sub = FlutterBluePlus.scanResults.listen((results) {
      for (final result in results) {
        final name = result.device.platformName;
        if (name == deviceName || result.advertisementData.advName == deviceName) {
          if (!completer.isCompleted) completer.complete(result.device);
        }
      }
    });
    _scanSub = sub;
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12));
    try {
      _device = await completer.future.timeout(const Duration(seconds: 13));
    } on TimeoutException {
      throw Exception('Robo-Face ESP32 not found. Check power and BLE firmware.');
    } finally {
      await FlutterBluePlus.stopScan();
      await sub.cancel();
      _scanSub = null;
    }

    final device = _device!;
    await device.connect(timeout: const Duration(seconds: 15), autoConnect: false);
    try { await device.requestMtu(100); } catch (_) { /* Keep the platform default MTU if negotiation is unavailable. */ }
    _connectionSub?.cancel();
    _connectionSub = device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _command = null;
        _status.add('Disconnected');
      }
    });
    final services = await device.discoverServices();
    final matchingServices = services.where((s) => s.serviceUuid == serviceUuid);
    if (matchingServices.isEmpty) throw Exception('Robo-Face BLE service was not found');
    final matchingCharacteristics = matchingServices.first.characteristics
        .where((c) => c.characteristicUuid == commandUuid);
    if (matchingCharacteristics.isEmpty) throw Exception('BLE command characteristic was not found');
    _command = matchingCharacteristics.first;
    if (_command!.properties.notify) {
      await _command!.setNotifyValue(true);
      _notifySub?.cancel();
      _notifySub = _command!.onValueReceived.listen((bytes) {
        try {
          final decoded = jsonDecode(utf8.decode(bytes));
          if (decoded is Map<String, dynamic>) _events.add(decoded);
        } catch (_) {
          // Ignore malformed/partial peripheral messages.
        }
      });
    }
    _status.add('Connected to Robo-Face');
    await home();
  }

  Future<void> send(Map<String, dynamic> command) async {
    final characteristic = _command;
    if (characteristic == null) throw Exception('ESP32 is not connected');
    final bytes = utf8.encode('${jsonEncode(command)}\n');
    await characteristic.write(bytes, withoutResponse: false);
  }

  Future<void> pan(int angle) => send({'cmd': 'pan', 'angle': angle.clamp(25, 155)});
  Future<void> tilt(int angle) => send({'cmd': 'tilt', 'angle': angle.clamp(35, 145)});
  Future<void> home() => send({'cmd': 'home'});
  Future<void> sweep() => send({'cmd': 'sweep'});

  Future<void> disconnect() async {
    await _notifySub?.cancel();
    await _connectionSub?.cancel();
    await _scanSub?.cancel();
    final device = _device;
    _device = null;
    _command = null;
    if (device != null) await device.disconnect();
    _status.add('Disconnected');
  }

  Future<void> dispose() async {
    await disconnect();
    await _events.close();
    await _status.close();
  }
}

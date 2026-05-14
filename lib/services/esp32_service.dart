import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as ws_status;
import '../models/door_event.dart';
import 'notification_service.dart';

enum ConnectionStatus { disconnected, connecting, connected, error }

class Esp32Service extends ChangeNotifier {
  ConnectionStatus _status = ConnectionStatus.disconnected;
  bool _isDoorOpen = false;
  String _statusMessage = 'Not connected';
  final List<DoorEvent> _events = [];

  String _ipAddress = '192.168.1.100';
  int _port = 81;

  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _reconnectTimer;
  bool _shouldReconnect = false;

  ConnectionStatus get status => _status;
  bool get isDoorOpen => _isDoorOpen;
  String get statusMessage => _statusMessage;
  List<DoorEvent> get events => List.unmodifiable(_events);
  String get ipAddress => _ipAddress;
  int get port => _port;
  bool get isConnected => _status == ConnectionStatus.connected;

  Esp32Service() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _ipAddress = prefs.getString('esp32_ip') ?? '192.168.1.100';
    _port = prefs.getInt('esp32_port') ?? 81;
    notifyListeners();
  }

  Future<void> saveSettings(String ip, int port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('esp32_ip', ip);
    await prefs.setInt('esp32_port', port);
    _ipAddress = ip;
    _port = port;
    notifyListeners();
    if (_shouldReconnect) {
      await disconnect();
      await connect();
    }
  }

  Future<void> connect() async {
    if (_status == ConnectionStatus.connecting ||
        _status == ConnectionStatus.connected) return;

    _shouldReconnect = true;
    _setStatus(ConnectionStatus.connecting, 'Connecting to $_ipAddress:$_port…');

    try {
      final uri = Uri.parse('ws://$_ipAddress:$_port');
      _channel = WebSocketChannel.connect(uri);

      await _channel!.ready.timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException('Connection timed out'),
      );

      _setStatus(ConnectionStatus.connected, 'Connected to $_ipAddress:$_port');

      _subscription = _channel!.stream.listen(
        _onMessage,
        onDone: _onDisconnected,
        onError: _onError,
        cancelOnError: false,
      );
    } catch (e) {
      _setStatus(ConnectionStatus.error, 'Failed: ${_friendlyError(e)}');
      _scheduleReconnect();
    }
  }

  Future<void> disconnect() async {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    await _subscription?.cancel();
    await _channel?.sink.close(ws_status.goingAway);
    _channel = null;
    _subscription = null;
    _setStatus(ConnectionStatus.disconnected, 'Disconnected');
  }

  void _onMessage(dynamic raw) {
    final message = raw.toString().trim().toLowerCase();
    if (message == 'door_open' || message == '1' || message == 'open') {
      _isDoorOpen = true;
      _addEvent(DoorEvent(timestamp: DateTime.now(), isOpen: true, message: 'Door opened'));
      NotificationService.showDoorOpenNotification();
    } else if (message == 'door_closed' || message == '0' || message == 'closed') {
      _isDoorOpen = false;
      _addEvent(DoorEvent(timestamp: DateTime.now(), isOpen: false, message: 'Door closed'));
      NotificationService.showDoorClosedNotification();
    }
    notifyListeners();
  }

  void _onDisconnected() {
    _channel = null;
    _subscription = null;
    _setStatus(ConnectionStatus.disconnected, 'Connection lost');
    if (_shouldReconnect) _scheduleReconnect();
  }

  void _onError(Object error) {
    _setStatus(ConnectionStatus.error, 'Error: ${_friendlyError(error)}');
    if (_shouldReconnect) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _statusMessage = 'Reconnecting in 5 s…';
    notifyListeners();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (_shouldReconnect) connect();
    });
  }

  void _addEvent(DoorEvent event) {
    _events.insert(0, event);
    if (_events.length > 50) _events.removeLast();
  }

  void clearEvents() {
    _events.clear();
    notifyListeners();
  }

  void _setStatus(ConnectionStatus s, String msg) {
    _status = s;
    _statusMessage = msg;
    notifyListeners();
  }

  String _friendlyError(Object e) {
    final s = e.toString();
    if (s.contains('Connection refused')) return 'Connection refused — check IP/port';
    if (s.contains('timed out')) return 'Timed out — is ESP32 online?';
    if (s.contains('Network')) return 'Network error';
    return s.length > 60 ? '${s.substring(0, 60)}…' : s;
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close(ws_status.goingAway);
    super.dispose();
  }
}

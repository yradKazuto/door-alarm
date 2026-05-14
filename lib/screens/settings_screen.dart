import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/esp32_service.dart';

class SettingsScreen extends StatefulWidget {
  final Esp32Service service;

  const SettingsScreen({super.key, required this.service});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ipController;
  late final TextEditingController _portController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ipController =
        TextEditingController(text: widget.service.ipAddress);
    _portController =
        TextEditingController(text: widget.service.port.toString());
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final ip = _ipController.text.trim();
    final port = int.parse(_portController.text.trim());

    await widget.service.saveSettings(ip, port);

    setState(() => _saving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings saved!'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    }
  }

  String? _validateIp(String? value) {
    if (value == null || value.isEmpty) return 'IP address is required';
    final parts = value.trim().split('.');
    if (parts.length != 4) return 'Enter a valid IPv4 address';
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null || n < 0 || n > 255) return 'Enter a valid IPv4 address';
    }
    return null;
  }

  String? _validatePort(String? value) {
    if (value == null || value.isEmpty) return 'Port is required';
    final n = int.tryParse(value.trim());
    if (n == null || n < 1 || n > 65535) return 'Port must be 1–65535';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF121212) : const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── ESP32 Connection Card ───────────────────────────────────────
              _SectionCard(
                title: 'ESP32 Connection',
                icon: Icons.router_outlined,
                child: Column(
                  children: [
                    // IP Address
                    _FieldLabel(label: 'IP Address'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _ipController,
                      validator: _validateIp,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[\d.]')),
                      ],
                      decoration: _inputDecoration(
                        hint: '192.168.1.100',
                        icon: Icons.lan_outlined,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Port
                    _FieldLabel(label: 'WebSocket Port'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _portController,
                      validator: _validatePort,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: _inputDecoration(
                        hint: '81',
                        icon: Icons.electrical_services_outlined,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Info text
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              size: 16, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Enter the local IP address of your ESP32 and the WebSocket port (default: 81). Both devices must be on the same Wi-Fi network.',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface
                                    .withOpacity(0.6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Status Card ─────────────────────────────────────────────────
              _SectionCard(
                title: 'Connection Status',
                icon: Icons.signal_wifi_statusbar_4_bar,
                child: _StatusRow(service: widget.service),
              ),

              const SizedBox(height: 16),

              // ── ESP32 Code Hint ─────────────────────────────────────────────
              _SectionCard(
                title: 'ESP32 Arduino Code Hint',
                icon: Icons.code_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Flash the following sketch to your ESP32. Connect your door sensor to GPIO 34 (or any INPUT pin).',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurface.withOpacity(0.65),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CodeBlock(code: _esp32Code),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Save Button ─────────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving…' : 'Save Settings',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A73E8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
      {required String hint, required IconData icon}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF0F0F0),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1A73E8), width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }
}

// ── Reusable Widgets ──────────────────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  const _FieldLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final Esp32Service service;
  const _StatusRow({required this.service});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    switch (service.status) {
      case ConnectionStatus.connected:
        color = Colors.green;
        label = 'Connected';
        break;
      case ConnectionStatus.connecting:
        color = Colors.orange;
        label = 'Connecting…';
        break;
      case ConnectionStatus.error:
        color = Colors.red;
        label = 'Error';
        break;
      case ConnectionStatus.disconnected:
        color = Colors.grey;
        label = 'Disconnected';
        break;
    }

    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 14)),
        const Spacer(),
        Text(
          '${service.ipAddress}:${service.port}',
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
      ],
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final String code;
  const _CodeBlock({required this.code});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0D0D0D) : const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
        ),
      ),
      child: SelectableText(
        code,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          height: 1.5,
        ),
      ),
    );
  }
}

const String _esp32Code = '''
#include <WiFi.h>
#include <WebSocketsServer.h>

const char* ssid     = "YOUR_WIFI_SSID";
const char* password = "YOUR_WIFI_PASSWORD";

#define DOOR_SENSOR_PIN 34
WebSocketsServer webSocket(81);

bool lastDoorState = false;

void webSocketEvent(uint8_t num, WStype_t type,
                    uint8_t* payload, size_t length) {}

void setup() {
  Serial.begin(115200);
  pinMode(DOOR_SENSOR_PIN, INPUT_PULLUP);
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) delay(500);
  Serial.println(WiFi.localIP());
  webSocket.begin();
  webSocket.onEvent(webSocketEvent);
}

void loop() {
  webSocket.loop();
  bool doorOpen = digitalRead(DOOR_SENSOR_PIN) == HIGH;
  if (doorOpen != lastDoorState) {
    lastDoorState = doorOpen;
    String msg = doorOpen ? "door_open" : "door_closed";
    webSocket.broadcastTXT(msg);
    delay(50); // debounce
  }
}''';

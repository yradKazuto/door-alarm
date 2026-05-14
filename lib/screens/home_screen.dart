import 'package:flutter/material.dart';
import '../services/esp32_service.dart';
import '../models/door_event.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final Esp32Service _service;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _service = Esp32Service();
    _service.addListener(_onServiceUpdate);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  void _onServiceUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceUpdate);
    _service.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Color get _statusColor {
    switch (_service.status) {
      case ConnectionStatus.connected:
        return Colors.green;
      case ConnectionStatus.connecting:
        return Colors.orange;
      case ConnectionStatus.error:
        return Colors.red;
      case ConnectionStatus.disconnected:
        return Colors.grey;
    }
  }

  IconData get _connectionIcon {
    switch (_service.status) {
      case ConnectionStatus.connected:
        return Icons.wifi;
      case ConnectionStatus.connecting:
        return Icons.wifi_find;
      case ConnectionStatus.error:
        return Icons.wifi_off;
      case ConnectionStatus.disconnected:
        return Icons.wifi_off;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        title: const Text(
          'Door Alarm',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(service: _service),
                ),
              );
            },
            tooltip: 'Settings',
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Connection Banner ──────────────────────────────────────────────
          _ConnectionBanner(service: _service, statusColor: _statusColor),

          // ── Door Status Card ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: _DoorStatusCard(
              isDoorOpen: _service.isDoorOpen,
              isConnected: _service.isConnected,
              pulseAnim: _pulseAnim,
            ),
          ),

          // ── Connect / Disconnect Button ────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _ConnectButton(service: _service),
          ),

          const SizedBox(height: 16),

          // ── Event Log Header ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Event Log',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (_service.events.isNotEmpty)
                  TextButton(
                    onPressed: _service.clearEvents,
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ),

          // ── Event List ────────────────────────────────────────────────────
          Expanded(
            child: _service.events.isEmpty
                ? _EmptyLog(isConnected: _service.isConnected)
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _service.events.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) =>
                        _EventTile(event: _service.events[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Connection Banner ──────────────────────────────────────────────────────────
class _ConnectionBanner extends StatelessWidget {
  final Esp32Service service;
  final Color statusColor;

  const _ConnectionBanner({required this.service, required this.statusColor});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              service.statusMessage,
              style: TextStyle(fontSize: 13, color: statusColor),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Door Status Card ───────────────────────────────────────────────────────────
class _DoorStatusCard extends StatelessWidget {
  final bool isDoorOpen;
  final bool isConnected;
  final Animation<double> pulseAnim;

  const _DoorStatusCard({
    required this.isDoorOpen,
    required this.isConnected,
    required this.pulseAnim,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final openColor = const Color(0xFFE53935);
    final closedColor = const Color(0xFF43A047);
    final unknownColor = Colors.grey;

    final Color cardColor = !isConnected
        ? unknownColor
        : isDoorOpen
            ? openColor
            : closedColor;

    final String label = !isConnected
        ? 'Unknown'
        : isDoorOpen
            ? 'DOOR OPEN'
            : 'DOOR CLOSED';

    final IconData icon = !isConnected
        ? Icons.sensor_door_outlined
        : isDoorOpen
            ? Icons.sensor_door
            : Icons.sensor_door_outlined;

    return AnimatedBuilder(
      animation: pulseAnim,
      builder: (_, __) {
        final scale = (isConnected && isDoorOpen) ? pulseAnim.value : 1.0;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: cardColor.withOpacity(0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 72, color: Colors.white),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                if (isConnected)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      isDoorOpen ? 'Alert! Intruder possible' : 'Secure',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 14,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Connect Button ─────────────────────────────────────────────────────────────
class _ConnectButton extends StatelessWidget {
  final Esp32Service service;
  const _ConnectButton({required this.service});

  @override
  Widget build(BuildContext context) {
    final isConnected = service.isConnected;
    final isConnecting = service.status == ConnectionStatus.connecting;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton.icon(
        onPressed: isConnecting
            ? null
            : () => isConnected ? service.disconnect() : service.connect(),
        icon: isConnecting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(isConnected ? Icons.link_off : Icons.link),
        label: Text(
          isConnecting
              ? 'Connecting…'
              : isConnected
                  ? 'Disconnect'
                  : 'Connect to ESP32',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isConnected
              ? Colors.red.shade600
              : const Color(0xFF1A73E8),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ── Event Tile ────────────────────────────────────────────────────────────────
class _EventTile extends StatelessWidget {
  final DoorEvent event;
  const _EventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: event.isOpen
              ? Colors.red.withOpacity(0.3)
              : Colors.green.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: event.isOpen
                  ? Colors.red.withOpacity(0.1)
                  : Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              event.isOpen ? Icons.sensor_door : Icons.sensor_door_outlined,
              color: event.isOpen ? Colors.red : Colors.green,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.message,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${event.formattedDate}  ${event.formattedTime}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.5),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            event.isOpen ? Icons.arrow_upward : Icons.arrow_downward,
            color: event.isOpen ? Colors.red : Colors.green,
            size: 18,
          ),
        ],
      ),
    );
  }
}

// ── Empty Log ─────────────────────────────────────────────────────────────────
class _EmptyLog extends StatelessWidget {
  final bool isConnected;
  const _EmptyLog({required this.isConnected});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history,
            size: 48,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.25),
          ),
          const SizedBox(height: 12),
          Text(
            isConnected
                ? 'No events yet.\nWaiting for door activity…'
                : 'Connect to ESP32\nto see door events.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/door_status.dart';
import 'services/door_lock_api.dart';
import 'widgets/device_settings_tab.dart';
import 'widgets/lock_hero_orb.dart';
import 'widgets/manual_lock_switch_card.dart';
import 'widgets/network_config_tab.dart';

void main() {
  runApp(const DoorLockApp());
}

class DoorLockApp extends StatelessWidget {
  const DoorLockApp({super.key, this.api});

  final DoorLockApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PSL Smart Door Lock',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF070B14),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          secondary: Color(0xFF38BDF8),
          surface: Color(0xFF101726),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF0C1220),
          surfaceTintColor: Colors.transparent,
          indicatorColor: const Color(0xFF10B981).withOpacity(0.32),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? const Color(0xFF34D399) : const Color(0xFF94A3B8),
              size: selected ? 25 : 23,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? const Color(0xFF34D399) : const Color(0xFF94A3B8),
            );
          }),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: Color(0xFF0F172A),
          contentTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      home: DoorControlScreen(api: api),
    );
  }
}

class DoorControlScreen extends StatefulWidget {
  const DoorControlScreen({super.key, this.api});

  final DoorLockApi? api;

  @override
  State<DoorControlScreen> createState() => _DoorControlScreenState();
}

class _DoorControlScreenState extends State<DoorControlScreen> {
  static const String _defaultIp = '10.81.100.72';

  late final DoorLockApi _api;
  late final bool _ownsApi;
  Timer? _pollTimer;

  int _tabIndex = 0;
  DoorStatus? _status;
  List<RecentUserRecord> _recentUsers = const [];
  bool _isOnline = false;
  bool _isBusy = false;
  bool _isPinging = false;
  bool _isSaving = false;
  bool _isRefreshing = false;
  int _consecutiveFailures = 0;
  String? _errorText;
  final List<AccessLogEntry> _logs = [];

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? DoorLockApi(host: _defaultIp);
    _refreshStatus().whenComplete(_scheduleNextPoll);
  }

  void _scheduleNextPoll() {
    _pollTimer?.cancel();
    if (!mounted) return;
    _pollTimer = Timer(const Duration(seconds: 3), () async {
      await _refreshStatus(silent: true);
      _scheduleNextPoll();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    if (_ownsApi) {
      _api.dispose();
    }
    super.dispose();
  }

  void _addLog(String title, String subtitle, bool isUnlock) {
    _logs.insert(
      0,
      AccessLogEntry(
        timestamp: DateTime.now(),
        title: title,
        subtitle: subtitle,
        isUnlock: isUnlock,
      ),
    );
    if (_logs.length > 20) {
      _logs.removeLast();
    }
  }

  Future<void> _refreshStatus({bool silent = false}) async {
    if (_isRefreshing || (silent && (_isBusy || _isSaving))) {
      return;
    }
    _isRefreshing = true;
    try {
      final next = await _api.fetchStatus();
      List<RecentUserRecord> recent = next.recentUsers;
      if (recent.isEmpty && !silent && _tabIndex == 0) {
        try {
          recent = await _api.fetchRecentUsers();
        } catch (_) {}
      }
      if (!mounted) return;
      final prevUnlocked = _status?.isUnlocked;
      setState(() {
        if (prevUnlocked != null && prevUnlocked != next.isUnlocked) {
          if (next.isUnlocked) {
            final who = next.employeeName.isNotEmpty
                ? next.employeeName
                : (next.employeeId.isNotEmpty
                    ? 'ID: ${next.employeeId}'
                    : 'Door unlocked');
            _addLog('Door Unlocked', who, true);
          } else {
            _addLog('Door Locked', 'Relay returned to locked state', false);
          }
        }
        _status = next;
        _recentUsers = recent;
        _consecutiveFailures = 0;
        _isOnline = true;
        _errorText = null;
      });
    } catch (_) {
      if (!mounted) return;
      _consecutiveFailures++;
      if (!silent || _consecutiveFailures >= 2) {
        setState(() {
          _isOnline = false;
          if (!silent || _consecutiveFailures >= 2) {
            _errorText = 'Cannot reach ${_api.host}';
          }
        });
      }
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _toggleManualSwitch(bool unlock) async {
    if (_isBusy) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    try {
      final next = await _api.setManualSwitch(unlock: unlock);
      if (!mounted) return;
      setState(() {
        _status = next;
        _isOnline = true;
        _addLog(
          unlock ? 'Manual Switch ON' : 'Manual Switch OFF',
          unlock ? 'Held open manually via app' : 'Locked manually via app',
          unlock,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Switch failed: check connection to ${_api.host}';
      });
      _showSnack('Failed to ${unlock ? 'unlock' : 'lock'} door: $e',
          isError: true);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _pulseUnlock({String? name, String? id}) async {
    if (_isBusy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    try {
      final next = await _api.pulseUnlock(name: name, id: id);
      if (!mounted) return;
      final sec = ((next.unlockDurationMs) / 1000).round();
      setState(() {
        _status = next;
        _isOnline = true;
        _addLog(
          'Quick Unlock (${sec}s)',
          (name != null && name.isNotEmpty)
              ? name
              : 'Auto-lock timer started',
          true,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Quick unlock failed';
      });
      _showSnack('Could not reach ESP32 at ${_api.host}: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _showCustomUnlockDialog() async {
    final nameCtrl = TextEditingController();
    final idCtrl = TextEditingController();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF101726),
        title: const Text('Custom Visitor Unlock'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Display Name',
                hintText: 'Guest / Staff Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: idCtrl,
              decoration: const InputDecoration(
                labelText: 'Employee / Visitor ID (optional)',
                hintText: 'e.g. 1024',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, {
              'name': nameCtrl.text.trim(),
              'id': idCtrl.text.trim(),
            }),
            child: const Text('Unlock Door'),
          ),
        ],
      ),
    );
    if (result != null) {
      await _pulseUnlock(name: result['name'], id: result['id']);
    }
  }

  Future<void> _triggerPing() async {
    if (_isPinging) return;
    setState(() => _isPinging = true);
    try {
      final next = await _api.triggerPing();
      if (!mounted) return;
      setState(() {
        _status = next;
        _isOnline = true;
      });
      _showSnack('4-host ICMP ping sweep started');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Ping request failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isPinging = false);
      }
    }
  }

  Future<void> _saveNetworkConfig({
    required String ip,
    required String subnet,
    required String gateway,
    required String dns1,
    required String dns2,
    required bool applyNow,
  }) async {
    setState(() => _isSaving = true);
    try {
      final next = await _api.updateNetworkConfig(
        ip: ip,
        subnet: subnet,
        gateway: gateway,
        dns1: dns1,
        dns2: dns2,
        applyNow: applyNow,
      );
      if (!mounted) return;
      setState(() {
        _status = next;
        if (applyNow && ip.isNotEmpty) {
          _api.host = ip;
        }
      });
      _showSnack(
        applyNow
            ? 'Network saved. Reconnecting to $ip...'
            : 'Network config saved to ESP32 flash',
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to save network config: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _saveLockTiming(int unlockMs, int cooldownMs) async {
    setState(() => _isSaving = true);
    try {
      final next = await _api.updateLockConfig(
        unlockDurationMs: unlockMs,
        cooldownMs: cooldownMs,
      );
      if (!mounted) return;
      setState(() => _status = next);
      _showSnack('Lock timing updated');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to update lock timing: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _setRotation(int rotation) async {
    try {
      final next = await _api.setScreenRotation(rotation);
      if (!mounted) return;
      setState(() => _status = next);
      _showSnack('Display rotation set to $rotation');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to update rotation: $e', isError: true);
    }
  }

  Future<void> _setInvert(bool invert) async {
    try {
      final next = await _api.setDisplayInvert(invert);
      if (!mounted) return;
      setState(() => _status = next);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to update display invert: $e', isError: true);
    }
  }

  Future<void> _rebootController() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF101726),
        title: const Text('Reboot ESP32?'),
        content: const Text(
          'The door controller will restart and reconnect to Wi-Fi in a few seconds.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF43F5E),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reboot'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _api.rebootController();
      if (!mounted) return;
      _showSnack('ESP32 rebooting...');
    } catch (e) {
      if (!mounted) return;
      _showSnack('Reboot request failed: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? const Color(0xFF991B1B) : const Color(0xFF065F46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color:
                  isError ? const Color(0xFFF43F5E) : const Color(0xFF10B981),
            ),
          ),
        ),
      );
  }

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatUptime(int seconds) {
    final mins = seconds ~/ 60;
    final rem = seconds % 60;
    if (mins == 0) return '${rem}s';
    final hrs = mins ~/ 60;
    if (hrs == 0) return '${mins}m ${rem}s';
    return '${hrs}h ${mins % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A1120),
              Color(0xFF070B14),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: _buildHeader(),
              ),
              if (_errorText != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                  child: _buildErrorBanner(_errorText!),
                ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildControlTab(),
                    NetworkConfigTab(
                      appHost: _api.host,
                      status: _status,
                      isOnline: _isOnline,
                      isPinging: _isPinging,
                      isSavingNetwork: _isSaving,
                      onChangeAppHost: (host) {
                        if (host.isEmpty) return;
                        setState(() => _api.host = host);
                        _refreshStatus();
                      },
                      onSaveNetworkConfig: _saveNetworkConfig,
                      onTriggerPing: _triggerPing,
                    ),
                    DeviceSettingsTab(
                      status: _status,
                      isSaving: _isSaving,
                      onSaveLockTiming: _saveLockTiming,
                      onSetRotation: _setRotation,
                      onSetInvert: _setInvert,
                      onReboot: _rebootController,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.lock_outline_rounded),
            selectedIcon: Icon(Icons.lock_open_rounded),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Icon(Icons.router_outlined),
            selectedIcon: Icon(Icons.router_rounded),
            label: 'Network',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildControlTab() {
    final bool isUnlocked = _status?.isUnlocked ?? false;
    final bool isManualHold = _status?.manualHold ?? false;
    final int remainingMs = _status?.remainingMs ?? 0;
    final int unlockSec = ((_status?.unlockDurationMs ?? 10000) / 1000).round();
    final String activeLabel = (_status != null && _status!.isUnlocked)
        ? (_status!.employeeName.isNotEmpty
            ? (_status!.employeeId.isNotEmpty
                ? '${_status!.employeeName} (${_status!.employeeId})'
                : _status!.employeeName)
            : '')
        : '';

    return RefreshIndicator(
      onRefresh: _refreshStatus,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          LockHeroOrb(
            isUnlocked: isUnlocked,
            isManualHold: isManualHold,
            remainingMs: remainingMs,
            activeLabel: activeLabel,
            isOnline: _isOnline,
            onTap: () => _toggleManualSwitch(!isUnlocked),
          ),
          const SizedBox(height: 22),
          ManualLockSwitchCard(
            isUnlocked: isUnlocked,
            isBusy: _isBusy,
            onChanged: _toggleManualSwitch,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isBusy ? null : () => _pulseUnlock(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF152238),
                    foregroundColor: const Color(0xFF38BDF8),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: const Color(0xFF38BDF8).withOpacity(0.35),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.timer_outlined, size: 19),
                  label: Text(
                    'Quick (${unlockSec}s)',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isBusy ? null : _showCustomUnlockDialog,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF152238),
                    foregroundColor: const Color(0xFFA78BFA),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: const Color(0xFFA78BFA).withOpacity(0.35),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                  label: const Text(
                    'Guest Pass',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isBusy ? null : () => _toggleManualSwitch(false),
              style: FilledButton.styleFrom(
                backgroundColor: isUnlocked
                    ? const Color(0xFF2A1420)
                    : const Color(0xFF111827),
                foregroundColor: isUnlocked
                    ? const Color(0xFFF43F5E)
                    : const Color(0xFF94A3B8),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: (isUnlocked
                            ? const Color(0xFFF43F5E)
                            : const Color(0xFF334155))
                        .withOpacity(0.45),
                  ),
                ),
              ),
              icon: const Icon(Icons.lock_rounded, size: 19),
              label: const Text(
                'Force Lock Immediately',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _buildQuickTelemetryStrip(),
          const SizedBox(height: 18),
          _buildRecentScansCard(),
          const SizedBox(height: 18),
          _buildActivitySection(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PSL SMART DOOR LOCK',
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Access Control',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF101726),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isOnline
                  ? const Color(0xFF10B981).withOpacity(0.45)
                  : const Color(0xFFF43F5E).withOpacity(0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isOnline
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF43F5E),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _isOnline ? 'ONLINE' : 'OFFLINE',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: () => setState(() => _tabIndex = 1),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFF101726),
          ),
          icon: const Icon(Icons.settings_ethernet_rounded, color: Colors.white),
          tooltip: 'Controller IP Config',
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2B131E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF43F5E).withOpacity(0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded,
              color: Color(0xFFF43F5E), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Color(0xFFFECDD3), fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: _refreshStatus,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickTelemetryStrip() {
    final rssi = _status?.rssi ?? 0;
    final uptime = _status != null ? _formatUptime(_status!.uptimeSec) : '--';
    final pingSummary = _status?.pingStatus ?? '--';

    return Row(
      children: [
        _statTile('IP', _api.host),
        const SizedBox(width: 8),
        _statTile('Wi-Fi', _isOnline ? '$rssi dBm' : '--'),
        const SizedBox(width: 8),
        _statTile('Uptime', uptime),
        const SizedBox(width: 8),
        _statTile('Ping', pingSummary),
      ],
    );
  }

  Widget _statTile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF101726),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1E293B)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentScansCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101726),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.face_retouching_natural_rounded,
                  color: Color(0xFF38BDF8), size: 18),
              SizedBox(width: 8),
              Text(
                'Recent Face / AI Scans',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_recentUsers.isEmpty)
            const Text(
              'No face scans recorded since boot.',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
            )
          else
            ..._recentUsers.take(5).map(
                  (u) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 14,
                          backgroundColor: Color(0xFF17253B),
                          child: Icon(Icons.person_rounded,
                              size: 16, color: Color(0xFF38BDF8)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            u.name.isNotEmpty
                                ? u.name
                                : (u.id.isNotEmpty ? 'ID: ${u.id}' : 'Authorized'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (u.id.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              u.id,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        Text(
                          '${u.ageSec}s ago',
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildActivitySection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101726),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, color: Color(0xFF10B981), size: 18),
              SizedBox(width: 8),
              Text(
                'App Activity Log',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  'Toggle the manual switch or scan at the door.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                ),
              ),
            )
          else
            ..._logs.take(6).map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: (entry.isUnlock
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF43F5E))
                                .withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            entry.isUnlock
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            size: 16,
                            color: entry.isUnlock
                                ? const Color(0xFF10B981)
                                : const Color(0xFFF43F5E),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                entry.subtitle,
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _formatClock(entry.timestamp),
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

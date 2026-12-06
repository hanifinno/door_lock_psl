import 'package:flutter/material.dart';
import '../models/door_status.dart';

class DeviceSettingsTab extends StatefulWidget {
  const DeviceSettingsTab({
    super.key,
    required this.status,
    required this.isSaving,
    required this.onSaveLockTiming,
    required this.onSetRotation,
    required this.onSetInvert,
    required this.onReboot,
  });

  final DoorStatus? status;
  final bool isSaving;
  final Future<void> Function(int unlockMs, int cooldownMs) onSaveLockTiming;
  final Future<void> Function(int rotation) onSetRotation;
  final Future<void> Function(bool invert) onSetInvert;
  final Future<void> Function() onReboot;

  @override
  State<DeviceSettingsTab> createState() => _DeviceSettingsTabState();
}

class _DeviceSettingsTabState extends State<DeviceSettingsTab> {
  double _unlockSec = 10;
  double _cooldownSec = 20;
  bool _synced = false;

  @override
  void initState() {
    super.initState();
    if (widget.status != null) {
      _unlockSec = (widget.status!.unlockDurationMs / 1000).clamp(3, 30);
      _cooldownSec = (widget.status!.cooldownMs / 1000).clamp(0, 60);
      _synced = true;
    }
  }

  @override
  void didUpdateWidget(covariant DeviceSettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_synced && widget.status != null) {
      _unlockSec = (widget.status!.unlockDurationMs / 1000).clamp(3, 30);
      _cooldownSec = (widget.status!.cooldownMs / 1000).clamp(0, 60);
      _synced = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentRotation = widget.status?.rotation ?? 0;
    final invertDisplay = widget.status?.invertDisplay ?? false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Container(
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
                  Icon(Icons.timer_rounded, color: Color(0xFF10B981), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Lock Timing & Watchdog Cooldown',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Auto-Lock Duration',
                    style: TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                  Text(
                    '${_unlockSec.round()}s',
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _unlockSec,
                min: 3,
                max: 30,
                divisions: 27,
                label: '${_unlockSec.round()}s',
                onChanged: (v) => setState(() => _unlockSec = v),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Same-Person Cooldown',
                    style: TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                  Text(
                    _cooldownSec.round() == 0
                        ? 'Disabled'
                        : '${_cooldownSec.round()}s',
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _cooldownSec,
                min: 0,
                max: 60,
                divisions: 12,
                label: '${_cooldownSec.round()}s',
                onChanged: (v) => setState(() => _cooldownSec = v),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.isSaving
                      ? null
                      : () => widget.onSaveLockTiming(
                            _unlockSec.round() * 1000,
                            _cooldownSec.round() * 1000,
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: const Color(0xFF04140E),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text(
                    'Save Timing to ESP32',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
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
                  Icon(Icons.display_settings_rounded,
                      color: Color(0xFF38BDF8), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'CYD Screen Controls',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Display Orientation',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: List.generate(4, (rot) {
                  final selected = currentRotation == rot;
                  return ChoiceChip(
                    label: Text('Rot $rot'),
                    selected: selected,
                    onSelected: (_) => widget.onSetRotation(rot),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Invert Display Colors',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  Switch.adaptive(
                    value: invertDisplay,
                    onChanged: widget.onSetInvert,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF18111C),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFF43F5E).withOpacity(0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.restart_alt_rounded,
                      color: Color(0xFFF43F5E), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'System Power',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Restart the ESP32 controller remotely if needed.',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onReboot,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFF43F5E),
                    side: BorderSide(
                      color: const Color(0xFFF43F5E).withOpacity(0.55),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.power_settings_new_rounded),
                  label: const Text(
                    'Reboot ESP32 Controller',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

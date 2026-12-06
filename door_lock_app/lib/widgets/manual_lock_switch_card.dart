import 'package:flutter/material.dart';

class ManualLockSwitchCard extends StatelessWidget {
  const ManualLockSwitchCard({
    super.key,
    required this.isUnlocked,
    required this.isBusy,
    required this.onChanged,
  });

  final bool isUnlocked;
  final bool isBusy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color accent =
        isUnlocked ? const Color(0xFF10B981) : const Color(0xFFF43F5E);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isUnlocked
              ? [const Color(0xFF0E2923), const Color(0xFF10192B)]
              : [const Color(0xFF1A1528), const Color(0xFF101726)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accent.withOpacity(0.45),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.14),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withOpacity(0.35)),
            ),
            child: Icon(
              isUnlocked ? Icons.power_rounded : Icons.shield_rounded,
              color: accent,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Manual Door Switch',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isUnlocked
                      ? 'ON · Door unlocked until switched OFF'
                      : 'OFF · Door locked & secured',
                  style: TextStyle(
                    color: accent.withOpacity(0.95),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (isBusy)
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            )
          else
            Transform.scale(
              scale: 1.15,
              child: Switch(
                key: const Key('manual_lock_switch'),
                value: isUnlocked,
                onChanged: onChanged,
                activeColor: Colors.white,
                activeTrackColor: const Color(0xFF10B981),
                inactiveThumbColor: const Color(0xFFE2E8F0),
                inactiveTrackColor: const Color(0xFF334155),
              ),
            ),
        ],
      ),
    );
  }
}

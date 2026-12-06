import 'package:flutter/material.dart';

class LockHeroOrb extends StatefulWidget {
  const LockHeroOrb({
    super.key,
    required this.isUnlocked,
    required this.isManualHold,
    required this.remainingMs,
    required this.activeLabel,
    required this.isOnline,
    this.onTap,
  });

  final bool isUnlocked;
  final bool isManualHold;
  final int remainingMs;
  final String activeLabel;
  final bool isOnline;
  final VoidCallback? onTap;

  @override
  State<LockHeroOrb> createState() => _LockHeroOrbState();
}

class _LockHeroOrbState extends State<LockHeroOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = !widget.isOnline
        ? const Color(0xFF64748B)
        : widget.isUnlocked
            ? const Color(0xFF10B981)
            : const Color(0xFF38BDF8);

    final Color secondaryGlow = !widget.isOnline
        ? const Color(0xFF334155)
        : widget.isUnlocked
            ? const Color(0xFF059669)
            : const Color(0xFF6366F1);

    final String statusHeading = !widget.isOnline
        ? 'OFFLINE'
        : widget.isUnlocked
            ? (widget.isManualHold ? 'UNLOCKED · HOLD' : 'UNLOCKED')
            : 'DOOR SECURED';

    final int remainingSec = (widget.remainingMs / 1000).ceil();
    final String statusSub = !widget.isOnline
        ? 'Check Wi-Fi & ESP32 IP'
        : widget.isUnlocked
            ? (widget.isManualHold
                ? 'Manual switch is ON · stays open'
                : 'Auto-locking in ${remainingSec}s')
            : 'Relay locked · Tap or switch ON';

    return GestureDetector(
      onTap: widget.onTap,
      child: Column(
        children: [
          SizedBox(
            width: 210,
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.isOnline)
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final t = _pulseController.value;
                      return Container(
                        width: 156 + (54 * t),
                        height: 156 + (54 * t),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: primaryColor.withOpacity((1 - t) * 0.45),
                            width: 2,
                          ),
                        ),
                      );
                    },
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  width: 162,
                  height: 162,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        primaryColor.withOpacity(0.28),
                        secondaryGlow.withOpacity(0.12),
                        const Color(0xFF0E1525),
                      ],
                      stops: const [0.0, 0.65, 1.0],
                    ),
                    border: Border.all(
                      color: primaryColor.withOpacity(0.65),
                      width: 2.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.28),
                        blurRadius: 34,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: anim,
                          child: child,
                        ),
                        child: Icon(
                          widget.isUnlocked
                              ? Icons.lock_open_rounded
                              : Icons.lock_rounded,
                          key: ValueKey<bool>(widget.isUnlocked),
                          size: 56,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: primaryColor.withOpacity(0.35),
                          ),
                        ),
                        child: Text(
                          widget.isUnlocked ? 'RELAY ON' : 'RELAY OFF',
                          style: TextStyle(
                            color: primaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            statusHeading,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            statusSub,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (widget.activeLabel.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF162136),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: primaryColor.withOpacity(0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user_rounded,
                      size: 15, color: primaryColor),
                  const SizedBox(width: 6),
                  Text(
                    widget.activeLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PingBreakdown {
  const PingBreakdown({
    required this.targetIp,
    required this.gateway,
    required this.dns1,
    required this.dns2,
  });

  final String targetIp;
  final String gateway;
  final String dns1;
  final String dns2;

  factory PingBreakdown.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const PingBreakdown(
        targetIp: '--',
        gateway: '--',
        dns1: '--',
        dns2: '--',
      );
    }
    return PingBreakdown(
      targetIp: (json['ip'] as String?) ?? '--',
      gateway: (json['gateway'] as String?) ?? '--',
      dns1: (json['dns1'] as String?) ?? '--',
      dns2: (json['dns2'] as String?) ?? '--',
    );
  }
}

class DoorStatus {
  const DoorStatus({
    required this.locked,
    required this.manualHold,
    required this.remainingMs,
    required this.employeeId,
    required this.employeeName,
    required this.time,
    required this.date,
    required this.ip,
    required this.configuredIp,
    required this.subnet,
    required this.gateway,
    required this.dns1,
    required this.dns2,
    required this.wifiConnected,
    required this.rssi,
    required this.unlockDurationMs,
    required this.cooldownMs,
    required this.rotation,
    required this.invertDisplay,
    required this.pingTarget,
    required this.pingStatus,
    required this.pingBreakdown,
    required this.recentUsers,
    required this.uptimeSec,
    this.message = '',
  });

  final bool locked;
  final bool manualHold;
  final int remainingMs;
  final String employeeId;
  final String employeeName;
  final String time;
  final String date;
  final String ip;
  final String configuredIp;
  final String subnet;
  final String gateway;
  final String dns1;
  final String dns2;
  final bool wifiConnected;
  final int rssi;
  final int unlockDurationMs;
  final int cooldownMs;
  final int rotation;
  final bool invertDisplay;
  final String pingTarget;
  final String pingStatus;
  final PingBreakdown pingBreakdown;
  final List<RecentUserRecord> recentUsers;
  final int uptimeSec;
  final String message;

  bool get isUnlocked => !locked;

  factory DoorStatus.fromJson(Map<String, dynamic> json) {
    final bool unlocked = json['unlocked'] == true || json['locked'] == false;
    final pingMap = json['ping_results'] is Map<String, dynamic>
        ? json['ping_results'] as Map<String, dynamic>
        : null;
    final recentList = json['recent_users'] is List
        ? (json['recent_users'] as List)
            .whereType<Map<String, dynamic>>()
            .map(RecentUserRecord.fromJson)
            .toList()
        : const <RecentUserRecord>[];
    return DoorStatus(
      locked: json['locked'] is bool ? json['locked'] as bool : !unlocked,
      manualHold: json['manual_hold'] == true,
      remainingMs: (json['remaining_ms'] as num?)?.toInt() ?? 0,
      employeeId: (json['employee_id'] as String?) ?? '',
      employeeName: (json['employee_name'] as String?) ?? '',
      time: (json['time'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      ip: (json['ip'] as String?) ?? '',
      configuredIp: (json['configured_ip'] as String?) ??
          (json['ip'] as String?) ??
          '10.81.100.72',
      subnet: (json['subnet'] as String?) ?? '255.255.255.0',
      gateway: (json['gateway'] as String?) ?? '10.81.100.254',
      dns1: (json['dns1'] as String?) ?? '172.16.60.9',
      dns2: (json['dns2'] as String?) ?? '172.16.60.8',
      wifiConnected: json['wifi'] == 'connected',
      rssi: (json['rssi'] as num?)?.toInt() ?? 0,
      unlockDurationMs: (json['unlock_duration_ms'] as num?)?.toInt() ?? 10000,
      cooldownMs: (json['cooldown_ms'] as num?)?.toInt() ?? 20000,
      rotation: (json['rotation'] as num?)?.toInt() ?? 0,
      invertDisplay: json['invert'] == true,
      pingTarget: (json['ping_target'] as String?) ?? '10.1.11.250',
      pingStatus: (json['ping_status'] as String?) ?? 'UNKNOWN',
      pingBreakdown: PingBreakdown.fromJson(pingMap),
      recentUsers: recentList,
      uptimeSec: (json['uptime_sec'] as num?)?.toInt() ?? 0,
      message: (json['message'] as String?) ?? '',
    );
  }
}

class RecentUserRecord {
  const RecentUserRecord({
    required this.id,
    required this.name,
    required this.ageSec,
  });

  final String id;
  final String name;
  final int ageSec;

  factory RecentUserRecord.fromJson(Map<String, dynamic> json) {
    return RecentUserRecord(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      ageSec: (json['age_sec'] as num?)?.toInt() ?? 0,
    );
  }
}

class AccessLogEntry {
  const AccessLogEntry({
    required this.timestamp,
    required this.title,
    required this.subtitle,
    required this.isUnlock,
  });

  final DateTime timestamp;
  final String title;
  final String subtitle;
  final bool isUnlock;
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/door_status.dart';

class DoorLockApi {
  DoorLockApi({
    required this.host,
    http.Client? client,
  }) : _client = client ?? http.Client();

  String host;
  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 4);

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleanHost =
        host.trim().replaceAll(RegExp(r'^https?://'), '').replaceAll('/', '');
    return Uri.http(cleanHost, path, query);
  }

  Future<DoorStatus> fetchStatus() async {
    final response = await _client.get(_uri('/status')).timeout(_timeout);
    return _parseStatusResponse(response);
  }

  /// Manual ON/OFF toggle:
  /// - [unlock] = true  -> `/on?hold=1&source=app` (stays unlocked until turned OFF)
  /// - [unlock] = false -> `/off` (locks immediately)
  Future<DoorStatus> setManualSwitch({required bool unlock}) async {
    final uri = unlock
        ? _uri('/on', {'hold': '1', 'source': 'app', 'name': 'MANUAL ON'})
        : _uri('/off');
    final response = await _client.get(uri).timeout(_timeout);
    return _parseStatusResponse(response);
  }

  /// Timed unlock pulse (`/on?source=app`), optionally with custom name/id.
  Future<DoorStatus> pulseUnlock({String? name, String? id}) async {
    final params = <String, String>{
      'source': 'app',
      'name': (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : 'MOBILE APP',
    };
    if (id != null && id.trim().isNotEmpty) {
      params['id'] = id.trim();
    }
    final response =
        await _client.get(_uri('/on', params)).timeout(_timeout);
    return _parseStatusResponse(response);
  }

  /// Triggers the 4-host ICMP ping sweep from the ESP32 (`/ping`).
  Future<DoorStatus> triggerPing() async {
    final response = await _client.get(_uri('/ping')).timeout(_timeout);
    return _parseStatusResponse(response);
  }

  /// Saves static IP, subnet mask, gateway, DNS1, and DNS2 to ESP32 NVS.
  Future<DoorStatus> updateNetworkConfig({
    required String ip,
    required String subnet,
    required String gateway,
    required String dns1,
    required String dns2,
    bool applyNow = true,
  }) async {
    final response = await _client
        .get(
          _uri('/config/network', {
            'ip': ip.trim(),
            'subnet': subnet.trim(),
            'gateway': gateway.trim(),
            'dns1': dns1.trim(),
            'dns2': dns2.trim(),
            'apply': applyNow ? '1' : '0',
          }),
        )
        .timeout(_timeout);
    return _parseStatusResponse(response);
  }

  /// Updates auto-lock duration and same-person cooldown on ESP32.
  Future<DoorStatus> updateLockConfig({
    required int unlockDurationMs,
    required int cooldownMs,
  }) async {
    final response = await _client
        .get(
          _uri('/config/lock', {
            'unlock_ms': unlockDurationMs.toString(),
            'cooldown_ms': cooldownMs.toString(),
          }),
        )
        .timeout(_timeout);
    return _parseStatusResponse(response);
  }

  Future<DoorStatus> setScreenRotation(int rotation) async {
    final response = await _client
        .get(_uri('/rotation', {'r': rotation.toString()}))
        .timeout(_timeout);
    return _parseStatusResponse(response);
  }

  Future<DoorStatus> setDisplayInvert(bool invert) async {
    final response = await _client
        .get(_uri('/invert', {'mode': invert ? '1' : '0'}))
        .timeout(_timeout);
    return _parseStatusResponse(response);
  }

  Future<List<RecentUserRecord>> fetchRecentUsers() async {
    final response = await _client.get(_uri('/recent')).timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('ESP32 returned HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['users'] is! List) {
      return const [];
    }
    return (decoded['users'] as List)
        .whereType<Map<String, dynamic>>()
        .map(RecentUserRecord.fromJson)
        .toList();
  }

  Future<DoorStatus> rebootController() async {
    final response = await _client.get(_uri('/reboot')).timeout(_timeout);
    return _parseStatusResponse(response);
  }

  DoorStatus _parseStatusResponse(http.Response response) {
    if (response.statusCode == 404) {
      throw Exception(
        'Endpoint ${response.request?.url.path ?? ''} not found (404). Upload latest firmware to ESP32.',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'HTTP ${response.statusCode}: ${response.body.isNotEmpty ? response.body : 'Empty response'}',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected JSON format from ESP32');
    }
    final status = DoorStatus.fromJson(decoded);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        status.message.isNotEmpty
            ? status.message
            : 'ESP32 returned HTTP ${response.statusCode}',
      );
    }
    return status;
  }

  void dispose() {
    _client.close();
  }
}

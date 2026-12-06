import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:door_lock_app/main.dart';
import 'package:door_lock_app/services/door_lock_api.dart';

void main() {
  testWidgets(
      'Manual ON/OFF switch and Controller IP/Gateway/DNS1/DNS2 config work',
      (WidgetTester tester) async {
    bool isUnlocked = false;
    bool isManualHold = false;
    String ip = '10.81.100.72';
    String subnet = '255.255.255.0';
    String gateway = '10.81.100.254';
    String dns1 = '172.16.60.9';
    String dns2 = '172.16.60.8';
    final List<Uri> requestedUris = [];

    final mockClient = MockClient((request) async {
      requestedUris.add(request.url);
      if (request.url.path == '/on') {
        isUnlocked = true;
        isManualHold = request.url.queryParameters['hold'] == '1';
      } else if (request.url.path == '/off') {
        isUnlocked = false;
        isManualHold = false;
      } else if (request.url.path == '/config/network') {
        ip = request.url.queryParameters['ip'] ?? ip;
        subnet = request.url.queryParameters['subnet'] ?? subnet;
        gateway = request.url.queryParameters['gateway'] ?? gateway;
        dns1 = request.url.queryParameters['dns1'] ?? dns1;
        dns2 = request.url.queryParameters['dns2'] ?? dns2;
      } else if (request.url.path == '/recent') {
        return http.Response(
          jsonEncode({
            'users': [
              {'id': '2021022804', 'name': 'Kaikobad Howlader', 'age_sec': 5},
            ],
          }),
          200,
        );
      }

      return http.Response(
        jsonEncode({
          'status': 'success',
          'success': true,
          'locked': !isUnlocked,
          'unlocked': isUnlocked,
          'manual_hold': isManualHold,
          'remaining_ms': isUnlocked && !isManualHold ? 10000 : 0,
          'employee_id': '',
          'employee_name': isUnlocked ? 'MANUAL ON' : '',
          'time': '12:17',
          'date': '06-12-2026',
          'ip': ip,
          'configured_ip': ip,
          'subnet': subnet,
          'gateway': gateway,
          'dns1': dns1,
          'dns2': dns2,
          'wifi': 'connected',
          'rssi': -55,
          'unlock_duration_ms': 10000,
          'cooldown_ms': 20000,
          'rotation': 0,
          'invert': false,
          'ping_target': '10.1.11.250',
          'ping_status': 'OK (3/3)',
          'ping_results': {
            'ip': 'OK (3/3)',
            'gateway': 'OK (3/3)',
            'dns1': 'OK (3/3)',
            'dns2': 'OK (3/3)',
          },
          'uptime_sec': 42,
        }),
        200,
      );
    });

    final api = DoorLockApi(host: '10.81.100.72', client: mockClient);
    await tester.pumpWidget(DoorLockApp(api: api));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('DOOR SECURED'), findsOneWidget);

    final switchFinder = find.byKey(const Key('manual_lock_switch'));
    await tester.tap(switchFinder);
    await tester.pump(const Duration(milliseconds: 100));

    expect(requestedUris.any((u) => u.path == '/on'), isTrue);
    expect(find.text('UNLOCKED · HOLD'), findsOneWidget);

    await tester.tap(switchFinder);
    await tester.pump(const Duration(milliseconds: 100));

    expect(requestedUris.any((u) => u.path == '/off'), isTrue);
    expect(find.text('DOOR SECURED'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Kaikobad Howlader'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kaikobad Howlader'), findsOneWidget);

    // Switch to Network tab and save IP/Gateway/DNS1/DNS2 config
    await tester.tap(find.text('Network'));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.enterText(find.byKey(const Key('cfg_ip_field')), '10.1.11.250');
    await tester.enterText(
        find.byKey(const Key('cfg_gateway_field')), '10.1.11.254');
    await tester.enterText(
        find.byKey(const Key('cfg_dns1_field')), '172.16.60.9');
    await tester.enterText(
        find.byKey(const Key('cfg_dns2_field')), '172.16.60.8');

    final saveBtn = find.byKey(const Key('save_network_button'));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(saveBtn);
    await tester.pump(const Duration(milliseconds: 100));

    final netCalls =
        requestedUris.where((u) => u.path == '/config/network').toList();
    expect(netCalls.isNotEmpty, isTrue);
    expect(netCalls.last.queryParameters['ip'], '10.1.11.250');
    expect(netCalls.last.queryParameters['gateway'], '10.1.11.254');
    expect(netCalls.last.queryParameters['dns1'], '172.16.60.9');
    expect(netCalls.last.queryParameters['dns2'], '172.16.60.8');
  });
}

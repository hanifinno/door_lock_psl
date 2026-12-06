import 'package:flutter/material.dart';
import '../models/door_status.dart';

class NetworkConfigTab extends StatefulWidget {
  const NetworkConfigTab({
    super.key,
    required this.appHost,
    required this.status,
    required this.isOnline,
    required this.isPinging,
    required this.isSavingNetwork,
    required this.onChangeAppHost,
    required this.onSaveNetworkConfig,
    required this.onTriggerPing,
  });

  final String appHost;
  final DoorStatus? status;
  final bool isOnline;
  final bool isPinging;
  final bool isSavingNetwork;
  final ValueChanged<String> onChangeAppHost;
  final Future<void> Function({
    required String ip,
    required String subnet,
    required String gateway,
    required String dns1,
    required String dns2,
    required bool applyNow,
  }) onSaveNetworkConfig;
  final VoidCallback onTriggerPing;

  @override
  State<NetworkConfigTab> createState() => _NetworkConfigTabState();
}

class _NetworkConfigTabState extends State<NetworkConfigTab> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _appHostCtrl;
  late final TextEditingController _ipCtrl;
  late final TextEditingController _subnetCtrl;
  late final TextEditingController _gatewayCtrl;
  late final TextEditingController _dns1Ctrl;
  late final TextEditingController _dns2Ctrl;
  bool _applyNow = true;
  bool _syncedFromDevice = false;

  @override
  void initState() {
    super.initState();
    _appHostCtrl = TextEditingController(text: widget.appHost);
    _ipCtrl = TextEditingController(
      text: widget.status?.configuredIp ?? '10.81.100.72',
    );
    _subnetCtrl = TextEditingController(
      text: widget.status?.subnet ?? '255.255.255.0',
    );
    _gatewayCtrl = TextEditingController(
      text: widget.status?.gateway ?? '10.81.100.254',
    );
    _dns1Ctrl = TextEditingController(
      text: widget.status?.dns1 ?? '172.16.60.9',
    );
    _dns2Ctrl = TextEditingController(
      text: widget.status?.dns2 ?? '172.16.60.8',
    );
    _syncedFromDevice = widget.status != null;
  }

  @override
  void didUpdateWidget(covariant NetworkConfigTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appHost != widget.appHost &&
        _appHostCtrl.text != widget.appHost) {
      _appHostCtrl.text = widget.appHost;
    }
    if (!_syncedFromDevice && widget.status != null) {
      _syncedFromDevice = true;
      _ipCtrl.text = widget.status!.configuredIp;
      _subnetCtrl.text = widget.status!.subnet;
      _gatewayCtrl.text = widget.status!.gateway;
      _dns1Ctrl.text = widget.status!.dns1;
      _dns2Ctrl.text = widget.status!.dns2;
    }
  }

  @override
  void dispose() {
    _appHostCtrl.dispose();
    _ipCtrl.dispose();
    _subnetCtrl.dispose();
    _gatewayCtrl.dispose();
    _dns1Ctrl.dispose();
    _dns2Ctrl.dispose();
    super.dispose();
  }

  String? _validateIpv4(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Required';
    final parts = v.split('.');
    if (parts.length != 4) return 'Invalid IPv4';
    for (final part in parts) {
      final num? n = int.tryParse(part);
      if (n == null || n < 0 || n > 255) return 'Invalid IPv4';
    }
    return null;
  }

  void _applyPreset({
    required String ip,
    required String mask,
    required String gw,
    required String dns1,
    required String dns2,
  }) {
    setState(() {
      _ipCtrl.text = ip;
      _subnetCtrl.text = mask;
      _gatewayCtrl.text = gw;
      _dns1Ctrl.text = dns1;
      _dns2Ctrl.text = dns2;
    });
  }

  Future<void> _submitConfig() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.onSaveNetworkConfig(
      ip: _ipCtrl.text.trim(),
      subnet: _subnetCtrl.text.trim(),
      gateway: _gatewayCtrl.text.trim(),
      dns1: _dns1Ctrl.text.trim(),
      dns2: _dns2Ctrl.text.trim(),
      applyNow: _applyNow,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ping = widget.status?.pingBreakdown ??
        const PingBreakdown(
          targetIp: '--',
          gateway: '--',
          dns1: '--',
          dns2: '--',
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        _buildAppTargetCard(),
        const SizedBox(height: 16),
        _buildControllerIpForm(),
        const SizedBox(height: 16),
        _buildPingSweepCard(ping),
      ],
    );
  }

  Widget _buildAppTargetCard() {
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
              Icon(Icons.link_rounded, color: Color(0xFF38BDF8), size: 18),
              SizedBox(width: 8),
              Text(
                'App Target Controller',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'ESP32 address this phone connects to over Wi-Fi',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('app_host_field'),
                  controller: _appHostCtrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'ESP32 Host IP',
                    hintText: '10.81.100.72',
                    filled: true,
                    fillColor: const Color(0xFF0A101D),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                key: const Key('connect_host_button'),
                onPressed: () =>
                    widget.onChangeAppHost(_appHostCtrl.text.trim()),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF38BDF8),
                  foregroundColor: const Color(0xFF070B14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Connect',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildControllerIpForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101726),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.settings_ethernet_rounded,
                    color: Color(0xFF10B981), size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Controller Static IP Config',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.status != null)
                  TextButton(
                    onPressed: () => _applyPreset(
                      ip: widget.status!.configuredIp,
                      mask: widget.status!.subnet,
                      gw: widget.status!.gateway,
                      dns1: widget.status!.dns1,
                      dns2: widget.status!.dns2,
                    ),
                    child: const Text('Sync'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('10.1.11.250 Preset',
                      style: TextStyle(fontSize: 11.5)),
                  onPressed: () => _applyPreset(
                    ip: '10.1.11.250',
                    mask: '255.255.255.0',
                    gw: '10.1.11.254',
                    dns1: '172.16.60.9',
                    dns2: '172.16.60.8',
                  ),
                ),
                ActionChip(
                  label: const Text('10.81.100.72 Preset',
                      style: TextStyle(fontSize: 11.5)),
                  onPressed: () => _applyPreset(
                    ip: '10.81.100.72',
                    mask: '255.255.255.0',
                    gw: '10.81.100.254',
                    dns1: '172.16.60.9',
                    dns2: '172.16.60.8',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _ipField(
              key: const Key('cfg_ip_field'),
              controller: _ipCtrl,
              label: 'IP Address',
              hint: '10.1.11.250',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ipField(
                    key: const Key('cfg_subnet_field'),
                    controller: _subnetCtrl,
                    label: 'Subnet Mask',
                    hint: '255.255.255.0',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ipField(
                    key: const Key('cfg_gateway_field'),
                    controller: _gatewayCtrl,
                    label: 'Gateway',
                    hint: '10.1.11.254',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ipField(
                    key: const Key('cfg_dns1_field'),
                    controller: _dns1Ctrl,
                    label: 'DNS 1',
                    hint: '172.16.60.9',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ipField(
                    key: const Key('cfg_dns2_field'),
                    controller: _dns2Ctrl,
                    label: 'DNS 2',
                    hint: '172.16.60.8',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reboot ESP32 immediately to apply',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Saves to flash memory and reconnects with the new IP',
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: _applyNow,
                  onChanged: (v) => setState(() => _applyNow = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('save_network_button'),
                onPressed: widget.isSavingNetwork ? null : _submitConfig,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: const Color(0xFF04140E),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: widget.isSavingNetwork
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  _applyNow ? 'Save & Reboot ESP32' : 'Save Network Config',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ipField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      validator: _validateIpv4,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFF0A101D),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        isDense: true,
      ),
    );
  }

  Widget _buildPingSweepCard(PingBreakdown ping) {
    final rssi = widget.status?.rssi ?? 0;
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
          Row(
            children: [
              const Icon(Icons.network_check_rounded,
                  color: Color(0xFF38BDF8), size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'ESP32 ICMP Ping Monitor',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                widget.isOnline ? '$rssi dBm' : 'Offline',
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _pingRow('Target IP · 10.1.11.250', ping.targetIp),
          _pingRow('Gateway · 10.1.11.254', ping.gateway),
          _pingRow('DNS 1 · 172.16.60.9', ping.dns1),
          _pingRow('DNS 2 · 172.16.60.8', ping.dns2),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('ping_sweep_button'),
              onPressed: widget.isPinging ? null : widget.onTriggerPing,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF38BDF8),
                side: BorderSide(
                  color: const Color(0xFF38BDF8).withOpacity(0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: widget.isPinging
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_ping_rounded, size: 18),
              label: const Text('Run 4-Host Ping Sweep'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pingRow(String label, String status) {
    final bool ok = status.startsWith('OK');
    final bool fail = status.startsWith('FAIL') || status.startsWith('ERR');
    final Color badgeColor = ok
        ? const Color(0xFF10B981)
        : fail
            ? const Color(0xFFF43F5E)
            : const Color(0xFF94A3B8);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0A101D),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF1A253A)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

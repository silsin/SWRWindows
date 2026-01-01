import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/vpn_provider.dart';
import '../services/vpn_manager.dart';
import '../models/vpn_config.dart';
import '../l10n/app_localizations.dart';

class VpnTestScreen extends StatefulWidget {
  const VpnTestScreen({super.key});

  @override
  State<VpnTestScreen> createState() => _VpnTestScreenState();
}

class _VpnTestScreenState extends State<VpnTestScreen> {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  String _testResult = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('vpn_test')),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Consumer<VPNProvider>(
              builder: (context, vpnProvider, child) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Text(
                          'VPN Status: ${vpnProvider.getStatusText()}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: vpnProvider.getStatusColor(),
                            shape: BoxShape.circle,
                          ),
                        ),
                        if (vpnProvider.currentConnection != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Connected to: ${vpnProvider.currentConnection!.name}',
                          ),
                          Text('Protocol: ${vpnProvider.getProtocolName()}'),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _testVpnManager,
              child: Text(l10n.t('test_vpn_manager')),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _testOpenVPN,
              child: Text(l10n.t('test_openvpn')),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _testWireGuard,
              child: Text(l10n.t('test_wireguard')),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _testCisco,
              child: Text(l10n.t('test_cisco')),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Test Results:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(_testResult.isEmpty ? 'No tests run yet' : _testResult),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _testVpnManager() async {
    setState(() {
      _testResult = 'Testing VPN Manager...\n';
    });

    try {
      final vpnManager = VpnManager();
      await vpnManager.initialize();

      final isSupported = await vpnManager.isVpnSupported();
      final protocols = vpnManager.getAvailableProtocols();

      setState(() {
        _testResult += '✅ VPN Manager initialized successfully\n';
        _testResult += '✅ VPN Supported: $isSupported\n';
        _testResult +=
            '✅ Available Protocols: ${protocols.map((p) => p.toString()).join(', ')}\n';
      });
    } catch (e) {
      setState(() {
        _testResult += '❌ VPN Manager test failed: $e\n';
      });
    }
  }

  void _testOpenVPN() async {
    setState(() {
      _testResult += '\nTesting OpenVPN...\n';
    });

    try {
      final vpnProvider = Provider.of<VPNProvider>(context, listen: false);

      final config = VpnConfig.getDefaultConfigs().firstWhere(
        (c) => c.protocol == VpnProtocol.openvpn,
      );

      final configMap = {
        'id': config.id,
        'name': config.name,
        'protocol': config.protocol.toString(),
        'server': config.server,
        'port': config.port,
        'username': config.username,
        'password': config.password,
        'config': config.config,
      };

      await vpnProvider.connect(configMap);

      setState(() {
        _testResult += '✅ OpenVPN connection test successful\n';
      });
    } catch (e) {
      setState(() {
        _testResult += '❌ OpenVPN test error: $e\n';
      });
    }
  }

  void _testWireGuard() async {
    setState(() {
      _testResult += '\nTesting WireGuard...\n';
    });

    try {
      final vpnProvider = Provider.of<VPNProvider>(context, listen: false);

      final config = VpnConfig.getDefaultConfigs().firstWhere(
        (c) => c.protocol == VpnProtocol.wireguard,
      );

      final configMap = {
        'id': config.id,
        'name': config.name,
        'protocol': config.protocol.toString(),
        'server': config.server,
        'port': config.port,
        'username': config.username,
        'password': config.password,
        'config': config.config,
      };

      await vpnProvider.connect(configMap);

      setState(() {
        _testResult += '✅ WireGuard connection test successful\n';
      });
    } catch (e) {
      setState(() {
        _testResult += '❌ WireGuard test error: $e\n';
      });
    }
  }

  void _testCisco() async {
    setState(() {
      _testResult += '\nTesting Cisco VPN...\n';
    });

    try {
      final vpnProvider = Provider.of<VPNProvider>(context, listen: false);

      final config = VpnConfig.getDefaultConfigs().firstWhere(
        (c) => c.protocol == VpnProtocol.cisco,
      );

      final configMap = {
        'id': config.id,
        'name': config.name,
        'protocol': config.protocol.toString(),
        'server': config.server,
        'port': config.port,
        'username': config.username,
        'password': config.password,
        'config': config.config,
      };

      await vpnProvider.connect(configMap);

      setState(() {
        _testResult += '✅ Cisco VPN connection test successful\n';
      });
    } catch (e) {
      setState(() {
        _testResult += '❌ Cisco VPN test error: $e\n';
      });
    }
  }
}

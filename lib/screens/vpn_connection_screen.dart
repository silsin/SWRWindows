import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/vpn_provider.dart';
import '../services/vpn_manager.dart';
import '../models/vpn_config.dart';
import 'ikev2_config_screen.dart';
import '../l10n/app_localizations.dart';

class VPNConnectionScreen extends StatefulWidget {
  const VPNConnectionScreen({super.key});

  @override
  State<VPNConnectionScreen> createState() => _VPNConnectionScreenState();
}

class _VPNConnectionScreenState extends State<VPNConnectionScreen> {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  final _formKey = GlobalKey<FormState>();
  final _serverController = TextEditingController();
  final _portController = TextEditingController();
  final _configController = TextEditingController();

  VpnProtocol _selectedProtocol = VpnProtocol.openvpn;
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _portController.text = '1194'; // Default OpenVPN port
  }

  @override
  void dispose() {
    _serverController.dispose();
    _portController.dispose();
    _configController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('vpn_connection')),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Consumer<VPNProvider>(
        builder: (context, vpnProvider, child) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status Card
                  _buildStatusCard(vpnProvider),

                  const SizedBox(height: 20),

                  // Protocol Selection
                  _buildProtocolSelector(),

                  const SizedBox(height: 20),

                  // IKEv2 Advanced Configuration Button
                  if (_selectedProtocol == VpnProtocol.ikev2)
                    _buildIKEv2ConfigButton(),

                  // Connection Form
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildServerField(),
                          const SizedBox(height: 16),
                          _buildPortField(),
                          const SizedBox(height: 16),
                          _buildCredentialsInfo(),
                          const SizedBox(height: 16),
                          _buildConfigField(),
                          const SizedBox(height: 20),
                          _buildConnectionButton(vpnProvider),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusCard(VPNProvider vpnProvider) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  Icons.circle,
                  color: vpnProvider.getStatusColor(),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  vpnProvider.getStatusText(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (vpnProvider.currentConnection != null) ...[
              const SizedBox(height: 8),
              Text(
                'Connected to: ${vpnProvider.currentConnection!.name}',
                style: const TextStyle(fontSize: 14),
              ),
              Text(
                'Protocol: ${vpnProvider.getProtocolName()}',
                style: const TextStyle(fontSize: 14),
              ),
            ],
            if (vpnProvider.errorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  vpnProvider.errorMessage!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProtocolSelector() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VPN Protocol',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...VpnProtocol.values.map((protocol) {
              return RadioListTile<VpnProtocol>(
                title: Row(
                  children: [
                    Icon(_getProtocolIcon(protocol)),
                    const SizedBox(width: 8),
                    Text(_getProtocolName(protocol)),
                  ],
                ),
                value: protocol,
                groupValue: _selectedProtocol,
                onChanged: (value) {
                  setState(() {
                    _selectedProtocol = value!;
                    _updateDefaultPort();
                  });
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildServerField() {
    return TextFormField(
      controller: _serverController,
      decoration: InputDecoration(
        labelText: l10n.t('server_address'),
        hintText: l10n.t('server_address_hint'),
        border: const OutlineInputBorder(),
        prefixIcon: Icon(Icons.dns),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter server address';
        }
        return null;
      },
    );
  }

  Widget _buildPortField() {
    return TextFormField(
      controller: _portController,
      decoration: InputDecoration(
        labelText: l10n.t('port'),
        hintText: '1194',
        border: const OutlineInputBorder(),
        prefixIcon: Icon(Icons.router),
      ),
      keyboardType: TextInputType.number,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter port number';
        }
        final port = int.tryParse(value);
        if (port == null || port < 1 || port > 65535) {
          return 'Please enter a valid port number (1-65535)';
        }
        return null;
      },
    );
  }

  Widget _buildCredentialsInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue.shade600),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'VPN will use your login credentials automatically',
              style: TextStyle(
                color: Colors.blue.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigField() {
    String labelText;
    String hintText;

    switch (_selectedProtocol) {
      case VpnProtocol.openvpn:
        labelText = 'OpenVPN Config';
        hintText = 'Paste your OpenVPN configuration here';
        break;
      case VpnProtocol.wireguard:
        labelText = 'WireGuard Config';
        hintText = 'Paste your WireGuard configuration here';
        break;
      case VpnProtocol.cisco:
        labelText = 'Cisco Group';
        hintText = 'Enter Cisco VPN group name (optional)';
        break;
      case VpnProtocol.v2ray:
        labelText = 'V2Ray UUID';
        hintText = 'Enter V2Ray UUID';
        break;
      case VpnProtocol.ikev2:
        labelText = 'Remote ID';
        hintText = 'Enter IKEv2 Remote ID (optional)';
        break;
      case VpnProtocol.system:
        labelText = 'System VPN Config';
        hintText = 'Paste your VPN configuration here';
        break;
    }

    return TextFormField(
      controller: _configController,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.settings),
      ),
      maxLines:
          _selectedProtocol == VpnProtocol.openvpn ||
              _selectedProtocol == VpnProtocol.wireguard ||
              _selectedProtocol == VpnProtocol.system
          ? 5
          : 1,
      validator: (value) {
        if (_selectedProtocol == VpnProtocol.openvpn ||
            _selectedProtocol == VpnProtocol.wireguard ||
            _selectedProtocol == VpnProtocol.v2ray ||
            _selectedProtocol == VpnProtocol.system) {
          if (value == null || value.isEmpty) {
            return 'Please enter configuration';
          }
        }
        return null;
      },
    );
  }

  Widget _buildConnectionButton(VPNProvider vpnProvider) {
    final isConnected = vpnProvider.isConnected;
    final isConnecting = vpnProvider.isConnecting || _isConnecting;
    final isDisconnecting = vpnProvider.isDisconnecting;

    if (isConnected) {
      return ElevatedButton.icon(
        onPressed: isDisconnecting ? null : () => _disconnect(vpnProvider),
        icon: const Icon(Icons.power_settings_new),
        label: Text(isDisconnecting ? 'Disconnecting...' : 'Disconnect'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed: isConnecting
          ? () =>
                _disconnect(vpnProvider) // Allow cancellation during connecting
          : () => _connect(vpnProvider),
      icon: const Icon(Icons.power_settings_new),
      label: Text(isConnecting ? 'Stop Connecting' : 'Connect'),
      style: ElevatedButton.styleFrom(
        backgroundColor: isConnecting ? Colors.orange : Colors.green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }

  void _updateDefaultPort() {
    switch (_selectedProtocol) {
      case VpnProtocol.openvpn:
        _portController.text = '1194';
        break;
      case VpnProtocol.wireguard:
        _portController.text = '51820';
        break;
      case VpnProtocol.cisco:
        _portController.text = '443';
        break;
      case VpnProtocol.v2ray:
        _portController.text = '443';
        break;
      case VpnProtocol.ikev2:
        _portController.text = '500';
        break;
      case VpnProtocol.system:
        _portController.text = '1194';
        break;
    }
  }

  String _getProtocolName(VpnProtocol protocol) {
    switch (protocol) {
      case VpnProtocol.openvpn:
        return 'OpenVPN';
      case VpnProtocol.wireguard:
        return 'WireGuard';
      case VpnProtocol.cisco:
        return 'Cisco VPN';
      case VpnProtocol.v2ray:
        return 'V2Ray';
      case VpnProtocol.ikev2:
        return 'IKEv2';
      case VpnProtocol.system:
        return 'System VPN';
    }
  }

  IconData _getProtocolIcon(VpnProtocol protocol) {
    switch (protocol) {
      case VpnProtocol.openvpn:
        return Icons.vpn_key;
      case VpnProtocol.wireguard:
        return Icons.security;
      case VpnProtocol.cisco:
        return Icons.business;
      case VpnProtocol.v2ray:
        return Icons.router;
      case VpnProtocol.ikev2:
        return Icons.wifi_lock;
      case VpnProtocol.system:
        return Icons.vpn_lock;
    }
  }

  Future<void> _connect(VPNProvider vpnProvider) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isConnecting = true;
    });

    try {
      final config = <String, dynamic>{'config': _configController.text};

      if (_selectedProtocol == VpnProtocol.cisco) {
        config['group'] = _configController.text;
      } else if (_selectedProtocol == VpnProtocol.v2ray) {
        config['uuid'] = _configController.text;
        config['network'] = 'tcp';
      } else if (_selectedProtocol == VpnProtocol.ikev2) {
        config['remoteId'] = _configController.text;
      }

      final configMap = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'name': _serverController.text,
        'protocol': _selectedProtocol.toString(),
        'server': _serverController.text,
        'port': int.parse(_portController.text),
        // Note: username and password will be automatically injected by VPNProvider
        'config': config,
      };

      await vpnProvider.connect(configMap);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('VPN connection established successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isConnecting = false;
      });
    }
  }

  Future<void> _disconnect(VPNProvider vpnProvider) async {
    try {
      await vpnProvider.disconnect();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('VPN disconnected successfully!'),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildIKEv2ConfigButton() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.security, color: Colors.blue[700]),
                const SizedBox(width: 8),
                const Text(
                  'IKEv2 Advanced Configuration',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Configure advanced IKEv2 settings with FlutterVPN strongSwan support',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openIKEv2ConfigScreen,
                icon: const Icon(Icons.settings),
                label: const Text('Advanced IKEv2 Settings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openIKEv2ConfigScreen() async {
    final result = await Navigator.push<VpnConfig>(
      context,
      MaterialPageRoute(builder: (context) => const IKEv2ConfigScreen()),
    );

    if (result != null) {
      // Update the form fields with the configuration
      setState(() {
        _serverController.text = result.server;
        _portController.text = result.port.toString();
        // Note: username and password are now handled automatically via stored login credentials

        // Set config field based on auth type
        if (result.flutterVpnAuthType == 'psk') {
          _configController.text = result.sharedSecret ?? '';
        } else {
          _configController.text = result.serverIdentifier ?? result.server;
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('IKEv2 configuration "${result.name}" loaded'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }
}

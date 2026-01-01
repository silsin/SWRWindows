import 'package:flutter/material.dart';
import '../models/vpn_config.dart';
import '../services/vpn_manager.dart';
import '../services/flutter_vpn_service.dart';
import '../l10n/app_localizations.dart';

/// IKEv2 Configuration Screen with FlutterVPN Support
///
/// This screen provides a specialized interface for configuring IKEv2 VPN connections
/// using the flutter_vpn package with strongSwan implementation.
///
/// Features:
/// - EAP and PSK authentication methods
/// - Advanced IKEv2 parameters
/// - FlutterVPN integration
/// - Real-time connection testing
class IKEv2ConfigScreen extends StatefulWidget {
  final VpnConfig? existingConfig;

  const IKEv2ConfigScreen({super.key, this.existingConfig});

  @override
  State<IKEv2ConfigScreen> createState() => _IKEv2ConfigScreenState();
}

class _IKEv2ConfigScreenState extends State<IKEv2ConfigScreen> {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  final _formKey = GlobalKey<FormState>();
  final FlutterVpnService _flutterVpnService = FlutterVpnService();

  // Basic configuration controllers
  late TextEditingController _nameController;
  late TextEditingController _serverController;
  late TextEditingController _portController;
  late TextEditingController _usernameController;
  late TextEditingController _passwordController;

  // IKEv2 specific controllers
  late TextEditingController _serverIdentifierController;
  late TextEditingController _clientIdentifierController;
  late TextEditingController _localIdentifierController;
  late TextEditingController _remoteIdentifierController;
  late TextEditingController _sharedSecretController;
  late TextEditingController _certificateDataController;
  late TextEditingController _certificatePasswordController;
  late TextEditingController _dnsServersController;

  // Configuration options
  String _authType = 'eap';
  String _encryption = 'AES-256';
  String _integrity = 'SHA256';
  String _dhGroup = '14';
  bool _natTraversal = true;
  bool _splitTunneling = false;
  bool _useFlutterVpn = true;

  // UI state
  bool _isLoading = false;
  bool _isTesting = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadExistingConfig();
  }

  void _initializeControllers() {
    _nameController = TextEditingController();
    _serverController = TextEditingController();
    _portController = TextEditingController(text: '500');
    _usernameController = TextEditingController();
    _passwordController = TextEditingController();
    _serverIdentifierController = TextEditingController();
    _clientIdentifierController = TextEditingController();
    _localIdentifierController = TextEditingController();
    _remoteIdentifierController = TextEditingController();
    _sharedSecretController = TextEditingController();
    _certificateDataController = TextEditingController();
    _certificatePasswordController = TextEditingController();
    _dnsServersController = TextEditingController(text: '8.8.8.8,8.8.4.4');
  }

  void _loadExistingConfig() {
    if (widget.existingConfig != null) {
      final config = widget.existingConfig!;
      _nameController.text = config.name;
      _serverController.text = config.server;
      _portController.text = config.port.toString();
      _usernameController.text = config.username;
      _passwordController.text = config.password;

      // Load IKEv2 specific settings
      _authType = config.authType ?? 'eap';
      _serverIdentifierController.text =
          config.serverIdentifier ?? config.server;
      _clientIdentifierController.text =
          config.clientIdentifier ?? config.username;
      _localIdentifierController.text =
          config.localIdentifier ?? config.username;
      _remoteIdentifierController.text =
          config.remoteIdentifier ?? config.server;
      _sharedSecretController.text = config.sharedSecret ?? '';
      _certificateDataController.text = config.certificateData ?? '';
      _certificatePasswordController.text = config.certificatePassword ?? '';

      _encryption = config.config['encryption'] ?? 'AES-256';
      _integrity = config.config['integrity'] ?? 'SHA256';
      _dhGroup = config.config['dhGroup'] ?? '14';
      _natTraversal = config.config['natTraversal'] ?? true;
      _splitTunneling = config.config['splitTunneling'] ?? false;
      _useFlutterVpn = config.useFlutterVpn;

      final dnsServers = config.config['dnsServers'] as List<String>?;
      if (dnsServers != null) {
        _dnsServersController.text = dnsServers.join(',');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _serverController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _serverIdentifierController.dispose();
    _clientIdentifierController.dispose();
    _localIdentifierController.dispose();
    _remoteIdentifierController.dispose();
    _sharedSecretController.dispose();
    _certificateDataController.dispose();
    _certificatePasswordController.dispose();
    _dnsServersController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingConfig == null
              ? 'New IKEv2 Configuration'
              : 'Edit IKEv2 Configuration',
        ),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showHelpDialog,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            _buildFlutterVpnBanner(),
            const SizedBox(height: 16),
            _buildBasicConfigSection(),
            const SizedBox(height: 24),
            _buildAuthenticationSection(),
            const SizedBox(height: 24),
            _buildAdvancedSection(),
            const SizedBox(height: 24),
            _buildTestSection(),
            const SizedBox(height: 32),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildFlutterVpnBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        border: Border.all(color: Colors.blue[200]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.security, color: Colors.blue[700]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FlutterVPN with strongSwan',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[700],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Professional IKEv2 implementation using strongSwan on Android and NEVPNManager on iOS',
                  style: TextStyle(fontSize: 12, color: Colors.blue[600]),
                ),
              ],
            ),
          ),
          Switch(
            value: _useFlutterVpn,
            onChanged: (value) {
              setState(() {
                _useFlutterVpn = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBasicConfigSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Basic Configuration',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Configuration Name',
                hintText: 'My IKEv2 VPN',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter a configuration name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _serverController,
              decoration: const InputDecoration(
                labelText: 'Server Address',
                hintText: 'vpn.example.com',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter server address';
                }
                return null;
              },
              onChanged: (value) {
                // Auto-fill identifiers if empty
                if (_serverIdentifierController.text.isEmpty) {
                  _serverIdentifierController.text = value;
                }
                if (_remoteIdentifierController.text.isEmpty) {
                  _remoteIdentifierController.text = value;
                }
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _portController,
              decoration: const InputDecoration(
                labelText: 'Port',
                hintText: '500',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter port number';
                }
                final port = int.tryParse(value);
                if (port == null || port < 1 || port > 65535) {
                  return 'Please enter a valid port number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter username';
                }
                return null;
              },
              onChanged: (value) {
                // Auto-fill identifiers if empty
                if (_clientIdentifierController.text.isEmpty) {
                  _clientIdentifierController.text = value;
                }
                if (_localIdentifierController.text.isEmpty) {
                  _localIdentifierController.text = value;
                }
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter password';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthenticationSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Authentication Method',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'eap',
                  label: Text(l10n.t('eap')),
                  icon: const Icon(Icons.account_circle),
                ),
                ButtonSegment(
                  value: 'psk',
                  label: Text(l10n.t('psk')),
                  icon: const Icon(Icons.key),
                ),
              ],
              selected: {_authType},
              onSelectionChanged: (Set<String> selection) {
                setState(() {
                  _authType = selection.first;
                });
              },
            ),
            const SizedBox(height: 16),
            if (_authType == 'psk') ...[
              TextFormField(
                controller: _sharedSecretController,
                decoration: const InputDecoration(
                  labelText: 'Pre-Shared Key (PSK)',
                  hintText: 'Enter your pre-shared key',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                validator: (value) {
                  if (_authType == 'psk' && (value == null || value.isEmpty)) {
                    return 'Please enter pre-shared key for PSK authentication';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                'PSK authentication uses a pre-shared key for mutual authentication',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ] else ...[
              TextFormField(
                controller: _certificateDataController,
                decoration: const InputDecoration(
                  labelText: 'Certificate Data (Optional)',
                  hintText: 'Base64 encoded certificate',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _certificatePasswordController,
                decoration: const InputDecoration(
                  labelText: 'Certificate Password (Optional)',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 8),
              Text(
                'EAP authentication uses username/password with optional certificates',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAdvancedSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Advanced Settings',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _serverIdentifierController,
                    decoration: const InputDecoration(
                      labelText: 'Server Identifier',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _clientIdentifierController,
                    decoration: const InputDecoration(
                      labelText: 'Client Identifier',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _localIdentifierController,
                    decoration: const InputDecoration(
                      labelText: 'Local Identifier',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _remoteIdentifierController,
                    decoration: const InputDecoration(
                      labelText: 'Remote Identifier',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _encryption,
                    decoration: const InputDecoration(
                      labelText: 'Encryption',
                      border: OutlineInputBorder(),
                    ),
                    items: ['AES-256', 'AES-128', '3DES']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _encryption = value!;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _integrity,
                    decoration: const InputDecoration(
                      labelText: 'Integrity',
                      border: OutlineInputBorder(),
                    ),
                    items: ['SHA256', 'SHA1', 'MD5']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _integrity = value!;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _dhGroup,
              decoration: const InputDecoration(
                labelText: 'Diffie-Hellman Group',
                border: OutlineInputBorder(),
              ),
              items: ['14', '15', '16', '17', '18', '19', '20', '21']
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text('${l10n.t('group')} $e'),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _dhGroup = value!;
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _dnsServersController,
              decoration: const InputDecoration(
                labelText: 'DNS Servers',
                hintText: '8.8.8.8,8.8.4.4',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: Text(l10n.t('nat_traversal')),
              subtitle: Text(l10n.t('nat_traversal_desc')),
              value: _natTraversal,
              onChanged: (value) {
                setState(() {
                  _natTraversal = value;
                });
              },
            ),
            SwitchListTile(
              title: Text(l10n.t('split_tunneling')),
              subtitle: Text(l10n.t('split_tunneling_desc')),
              value: _splitTunneling,
              onChanged: (value) {
                setState(() {
                  _splitTunneling = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Connection Test',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isTesting ? null : _testConnection,
              icon: _isTesting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_check),
              label: Text(_isTesting ? 'Testing...' : 'Test Connection'),
            ),
            if (_testResult != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _testResult!.contains('Success')
                      ? Colors.green[50]
                      : Colors.red[50],
                  border: Border.all(
                    color: _testResult!.contains('Success')
                        ? Colors.green[200]!
                        : Colors.red[200]!,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _testResult!.contains('Success')
                          ? Icons.check_circle
                          : Icons.error,
                      color: _testResult!.contains('Success')
                          ? Colors.green[700]
                          : Colors.red[700],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _testResult!,
                        style: TextStyle(
                          color: _testResult!.contains('Success')
                              ? Colors.green[700]
                              : Colors.red[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _isLoading ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: ElevatedButton(
            onPressed: _isLoading ? null : _saveConfiguration,
            child: _isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ),
      ],
    );
  }

  Future<void> _testConnection() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    try {
      final config = _buildVpnConfig();
      final connection = config.toVpnConnection();

      final success = await _flutterVpnService.testConnection(connection);

      setState(() {
        _testResult = success
            ? 'Success: Server is reachable'
            : 'Failed: Cannot reach server';
      });
    } catch (e) {
      setState(() {
        _testResult = 'Error: $e';
      });
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _saveConfiguration() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final config = _buildVpnConfig();

      // Save configuration logic would go here
      // For now, just show success and navigate back

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('IKEv2 configuration saved successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, config);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving configuration: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  VpnConfig _buildVpnConfig() {
    final dnsServers = _dnsServersController.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return VpnConfig.create(
      name: _nameController.text,
      protocol: VpnProtocol.ikev2,
      server: _serverController.text,
      port: int.parse(_portController.text),
      username: _usernameController.text,
      password: _passwordController.text,
      config: {
        'authType': _authType,
        'useFlutterVpn': _useFlutterVpn,
        'serverIdentifier': _serverIdentifierController.text,
        'clientIdentifier': _clientIdentifierController.text,
        'localIdentifier': _localIdentifierController.text,
        'remoteIdentifier': _remoteIdentifierController.text,
        'sharedSecret': _sharedSecretController.text,
        'psk': _sharedSecretController.text,
        'certificateData': _certificateDataController.text,
        'certificatePassword': _certificatePasswordController.text,
        'encryption': _encryption,
        'integrity': _integrity,
        'dhGroup': _dhGroup,
        'natTraversal': _natTraversal,
        'splitTunneling': _splitTunneling,
        'dnsServers': dnsServers,
      },
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('IKEv2 Configuration Help'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Authentication Methods:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                '• EAP: Username/password authentication with optional certificates',
              ),
              Text('• PSK: Pre-shared key authentication'),
              SizedBox(height: 16),
              Text(
                'Advanced Settings:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text('• Server/Client Identifiers: Used for peer identification'),
              Text('• Encryption: AES-256 recommended for security'),
              Text('• Integrity: SHA256 recommended for security'),
              Text('• DH Group: 14 or higher recommended'),
              Text('• NAT Traversal: Enable if behind NAT/firewall'),
              Text(
                '• Split Tunneling: Route only specific traffic through VPN',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

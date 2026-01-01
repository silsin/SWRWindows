import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/vpn_config.dart';
import '../providers/vpn_provider.dart';
import '../services/vpn_manager.dart';
import '../l10n/app_localizations.dart';

class VpnConfigurationsScreen extends StatefulWidget {
  const VpnConfigurationsScreen({super.key});

  @override
  State<VpnConfigurationsScreen> createState() =>
      _VpnConfigurationsScreenState();
}

class _VpnConfigurationsScreenState extends State<VpnConfigurationsScreen> {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  List<VpnConfig> _configurations = [];

  @override
  void initState() {
    super.initState();
    _loadConfigurations();
  }

  void _loadConfigurations() {
    // Load default configurations for now
    setState(() {
      _configurations = VpnConfig.getDefaultConfigs();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('vpn_configurations')),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddConfigurationDialog(),
          ),
        ],
      ),
      body: _configurations.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _configurations.length,
              itemBuilder: (context, index) {
                final config = _configurations[index];
                return _buildConfigurationCard(config);
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.vpn_key_outlined, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No VPN Configurations',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your first VPN configuration to get started',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _showAddConfigurationDialog(),
            icon: const Icon(Icons.add),
            label: Text(l10n.t('add_configuration')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigurationCard(VpnConfig config) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _getProtocolColor(config.protocol).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _getProtocolIcon(config.protocol),
            color: _getProtocolColor(config.protocol),
          ),
        ),
        title: Text(
          config.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${config.server}:${config.port}'),
            Text(
              _getProtocolName(config.protocol),
              style: TextStyle(
                color: _getProtocolColor(config.protocol),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => _handleMenuAction(value, config),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'connect',
              child: Row(
                children: [
                  const Icon(Icons.power_settings_new, color: Colors.green),
                  const SizedBox(width: 8),
                  Text(l10n.t('connect')),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  const Icon(Icons.edit, color: Colors.blue),
                  const SizedBox(width: 8),
                  Text(l10n.t('edit')),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'duplicate',
              child: Row(
                children: [
                  const Icon(Icons.copy, color: Colors.orange),
                  const SizedBox(width: 8),
                  Text(l10n.t('duplicate')),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, color: Colors.red),
                  SizedBox(width: 8),
                  Text(l10n.t('delete')),
                ],
              ),
            ),
          ],
        ),
        onTap: () => _connectToConfiguration(config),
      ),
    );
  }

  void _handleMenuAction(String action, VpnConfig config) {
    switch (action) {
      case 'connect':
        _connectToConfiguration(config);
        break;
      case 'edit':
        _showEditConfigurationDialog(config);
        break;
      case 'duplicate':
        _duplicateConfiguration(config);
        break;
      case 'delete':
        _showDeleteConfirmation(config);
        break;
    }
  }

  void _connectToConfiguration(VpnConfig config) {
    final vpnProvider = Provider.of<VPNProvider>(context, listen: false);

    final configMap = {
      'id': config.id,
      'name': config.name,
      'protocol': config.protocol,
      'server': config.server,
      'port': config.port,
      'username': config.username,
      'password': config.password,
      'config': config.config,
    };

    vpnProvider
        .connect(configMap)
        .then((_) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Connected to ${config.name}'),
              backgroundColor: Colors.green,
            ),
          );
        })
        .catchError((error) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Connection failed: $error'),
              backgroundColor: Colors.red,
            ),
          );
        });
  }

  void _showAddConfigurationDialog() {
    showDialog(
      context: context,
      builder: (context) => const VpnConfigurationDialog(),
    ).then((result) {
      if (result != null) {
        setState(() {
          _configurations.add(result);
        });
      }
    });
  }

  void _showEditConfigurationDialog(VpnConfig config) {
    showDialog(
      context: context,
      builder: (context) => VpnConfigurationDialog(config: config),
    ).then((result) {
      if (result != null) {
        setState(() {
          final index = _configurations.indexWhere((c) => c.id == config.id);
          if (index != -1) {
            _configurations[index] = result;
          }
        });
      }
    });
  }

  void _duplicateConfiguration(VpnConfig config) {
    final newConfig = config.copyWith(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: '${config.name} (Copy)',
      createdAt: DateTime.now(),
    );

    setState(() {
      _configurations.add(newConfig);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Duplicated ${config.name}'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _showDeleteConfirmation(VpnConfig config) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.t('delete_configuration')),
        content: Text('${l10n.t('delete_confirm')} "${config.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.t('cancel')),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _configurations.removeWhere((c) => c.id == config.id);
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Deleted ${config.name}'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Color _getProtocolColor(VpnProtocol protocol) {
    switch (protocol) {
      case VpnProtocol.openvpn:
        return Colors.blue;
      case VpnProtocol.wireguard:
        return Colors.green;
      case VpnProtocol.cisco:
        return Colors.orange;
      case VpnProtocol.v2ray:
        return Colors.purple;
      case VpnProtocol.ikev2:
        return Colors.teal;
      case VpnProtocol.system:
        return Colors.indigo;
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
}

class VpnConfigurationDialog extends StatefulWidget {
  final VpnConfig? config;

  const VpnConfigurationDialog({super.key, this.config});

  @override
  State<VpnConfigurationDialog> createState() => _VpnConfigurationDialogState();
}

class _VpnConfigurationDialogState extends State<VpnConfigurationDialog> {
  AppLocalizations get l10n => AppLocalizations.of(context);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _serverController = TextEditingController();
  final _portController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _configController = TextEditingController();

  VpnProtocol _selectedProtocol = VpnProtocol.openvpn;

  @override
  void initState() {
    super.initState();
    if (widget.config != null) {
      final config = widget.config!;
      _nameController.text = config.name;
      _serverController.text = config.server;
      _portController.text = config.port.toString();
      _usernameController.text = config.username;
      _passwordController.text = config.password;
      _selectedProtocol = config.protocol;

      if (config.protocol == VpnProtocol.openvpn ||
          config.protocol == VpnProtocol.wireguard ||
          config.protocol == VpnProtocol.system) {
        _configController.text = config.config['config'] ?? '';
      } else if (config.protocol == VpnProtocol.cisco) {
        _configController.text = config.config['group'] ?? '';
      } else if (config.protocol == VpnProtocol.v2ray) {
        _configController.text = config.config['uuid'] ?? '';
      } else if (config.protocol == VpnProtocol.ikev2) {
        _configController.text = config.config['remoteId'] ?? '';
      }
    } else {
      _portController.text = '1194';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _serverController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _configController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.config == null
            ? l10n.t('add_configuration')
            : l10n.t('edit_configuration'),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: l10n.t('configuration_name'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.t('please_enter_name');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<VpnProtocol>(
                value: _selectedProtocol,
                decoration: InputDecoration(
                  labelText: l10n.t('protocol'),
                  border: const OutlineInputBorder(),
                ),
                items: VpnProtocol.values.map((protocol) {
                  return DropdownMenuItem(
                    value: protocol,
                    child: Text(_getProtocolName(protocol)),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedProtocol = value!;
                    _updateDefaultPort();
                  });
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _serverController,
                decoration: InputDecoration(
                  labelText: l10n.t('server_address'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.t('please_enter_server_address');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _portController,
                decoration: InputDecoration(
                  labelText: l10n.t('port'),
                  border: const OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.t('please_enter_port');
                  }
                  final port = int.tryParse(value);
                  if (port == null || port < 1 || port > 65535) {
                    return l10n.t('please_enter_valid_port');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _usernameController,
                decoration: InputDecoration(
                  labelText: l10n.t('username'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.t('please_enter_username');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: l10n.t('password'),
                  border: const OutlineInputBorder(),
                ),
                obscureText: true,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.t('please_enter_password');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _configController,
                decoration: InputDecoration(
                  labelText: _getConfigLabel(),
                  border: const OutlineInputBorder(),
                ),
                maxLines:
                    _selectedProtocol == VpnProtocol.openvpn ||
                        _selectedProtocol == VpnProtocol.wireguard
                    ? 5
                    : 1,
                validator: (value) {
                  if (_selectedProtocol == VpnProtocol.openvpn ||
                      _selectedProtocol == VpnProtocol.wireguard ||
                      _selectedProtocol == VpnProtocol.v2ray) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter configuration';
                    }
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saveConfiguration,
          child: Text(widget.config == null ? 'Add' : 'Save'),
        ),
      ],
    );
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

  String _getConfigLabel() {
    switch (_selectedProtocol) {
      case VpnProtocol.openvpn:
        return 'OpenVPN Configuration';
      case VpnProtocol.wireguard:
        return 'WireGuard Configuration';
      case VpnProtocol.cisco:
        return 'Cisco Group (optional)';
      case VpnProtocol.v2ray:
        return 'V2Ray UUID';
      case VpnProtocol.ikev2:
        return 'Remote ID (optional)';
      case VpnProtocol.system:
        return 'System VPN Configuration';
    }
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

  void _saveConfiguration() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final config = <String, dynamic>{};

    if (_selectedProtocol == VpnProtocol.openvpn ||
        _selectedProtocol == VpnProtocol.wireguard ||
        _selectedProtocol == VpnProtocol.system) {
      config['config'] = _configController.text;
    } else if (_selectedProtocol == VpnProtocol.cisco) {
      config['group'] = _configController.text;
    } else if (_selectedProtocol == VpnProtocol.v2ray) {
      config['uuid'] = _configController.text;
      config['network'] = 'tcp';
    } else if (_selectedProtocol == VpnProtocol.ikev2) {
      config['remoteId'] = _configController.text;
    }

    final vpnConfig = VpnConfig.create(
      name: _nameController.text,
      protocol: _selectedProtocol,
      server: _serverController.text,
      port: int.parse(_portController.text),
      username: _usernameController.text,
      password: _passwordController.text,
      config: config,
    );

    Navigator.pop(context, vpnConfig);
  }
}

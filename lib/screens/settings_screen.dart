import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
// import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../l10n/app_localizations.dart';
import 'home_screen.dart';
import 'home_screen_simple.dart';
import 'home_screen_minimal.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _autoConnect = false;
  bool _killSwitch = true;
  bool _notifications = true;
  bool _splitTunneling = false;
  String _dns = 'Automatic';
  List<String> _selectedApps = [];
  String _appTheme = 'current'; // 'current' or 'simple'

  List<Map<String, dynamic>> _availableApps = [];
  bool _isLoadingApps = false;

  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadInstalledApps();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _autoConnect = prefs.getBool('autoConnect') ?? false;
      _killSwitch = prefs.getBool('killSwitch') ?? true;
      _notifications = prefs.getBool('notifications') ?? true;
      _splitTunneling = prefs.getBool('splitTunneling') ?? false;
      _dns = prefs.getString('dns') ?? 'Automatic';
      _selectedApps = prefs.getStringList('selectedApps') ?? [];
      _appTheme = prefs.getString('appTheme') ?? 'current';
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoConnect', _autoConnect);
    await prefs.setBool('killSwitch', _killSwitch);
    await prefs.setBool('notifications', _notifications);
    await prefs.setBool('splitTunneling', _splitTunneling);
    await prefs.setString('dns', _dns);
    await prefs.setStringList('selectedApps', _selectedApps);
    await prefs.setString('appTheme', _appTheme);
  }

  Future<void> _navigateToHomeWithTheme() async {
    print('💾 [SETTINGS] Saving theme: "$_appTheme"');

    // Ensure theme is saved
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('appTheme', _appTheme);

    // Verify it saved
    final saved = prefs.getString('appTheme');
    print('✅ [SETTINGS] Verified saved theme: "$saved"');
    print('🔍 [SETTINGS] All keys after save: ${prefs.getKeys()}');

    // Small delay to ensure save completes
    await Future.delayed(const Duration(milliseconds: 100));

    if (!mounted) return;

    print('🚀 [SETTINGS] Navigating to home with theme: "$_appTheme"');

    // Navigate to the correct home screen based on selected theme
    Widget homeScreen;
    switch (_appTheme) {
      case 'simple':
        homeScreen = const HomeScreenSimple();
        break;
      case 'minimal':
        homeScreen = const HomeScreenMinimal();
        break;
      default:
        homeScreen = const HomeScreen();
    }

    // Replace all routes with the new home screen
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => homeScreen),
      (route) => false,
    );
  }

  Future<void> _loadInstalledApps() async {
    setState(() {
      _isLoadingApps = true;
    });

    try {
      // Get all installed apps using platform channel
      List<dynamic> installedApps = [];
      try {
        const platform = MethodChannel('com.megavpn.apps');
        installedApps = await platform.invokeMethod('getInstalledApps');
      } catch (e) {
        // Fallback: create a basic list
        installedApps = [];
      }

      // Filter out system apps and convert to our format
      List<Map<String, dynamic>> userApps = [];

      for (dynamic app in installedApps) {
        // Skip system apps
        if (app['isSystemApp'] == false) {
          userApps.add({
            'name': app['appName'] ?? 'Unknown App',
            'package': app['packageName'] ?? '',
            'icon': app['iconPath'] ?? '',
            'isSystemApp': false,
          });
        }
      }

      if (!mounted) return;
      setState(() {
        _availableApps = userApps;
        _isLoadingApps = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _availableApps = [];
        _isLoadingApps = false;
      });
    }
  }

  Future<void> _refreshAppsList() async {
    await _loadInstalledApps();
  }

  void _showDnsSelectionDialog() {
    String selectedDns = _dns; // Local variable to track selection

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog.fullscreen(
          backgroundColor: Colors.white,
          child: SafeArea(
            child: Column(
              children: [
                // Header with gradient background
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.blue.shade600, Colors.blue.shade800],
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.dns,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('dns_server'),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              l10n.t('choose_dns_server'),
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // DNS Options
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _buildDnsOptionDialog(
                        l10n.t('automatic'),
                        l10n.t('use_isp_dns'),
                        Icons.auto_awesome,
                        Colors.green.shade700,
                        l10n.t('fastest_available'),
                        selectedDns,
                        (value) {
                          setDialogState(() {
                            selectedDns = value;
                          });
                        },
                      ),
                      _buildDnsOptionDialog(
                        l10n.t('google_dns'),
                        l10n.t('google_dns_desc'),
                        Icons.security,
                        Colors.blue.shade700,
                        l10n.t('fast_secure'),
                        selectedDns,
                        (value) {
                          setDialogState(() {
                            selectedDns = value;
                          });
                        },
                      ),
                      _buildDnsOptionDialog(
                        l10n.t('cloudflare_dns'),
                        l10n.t('cloudflare_dns_desc'),
                        Icons.cloud,
                        Colors.orange.shade700,
                        l10n.t('privacy_first'),
                        selectedDns,
                        (value) {
                          setDialogState(() {
                            selectedDns = value;
                          });
                        },
                      ),
                      _buildDnsOptionDialog(
                        l10n.t('opendns'),
                        l10n.t('opendns_desc'),
                        Icons.network_check,
                        Colors.purple.shade700,
                        l10n.t('reliable'),
                        selectedDns,
                        (value) {
                          setDialogState(() {
                            selectedDns = value;
                          });
                        },
                      ),
                      _buildDnsOptionDialog(
                        l10n.t('quad9_dns'),
                        l10n.t('quad9_dns_desc'),
                        Icons.shield,
                        Colors.red.shade700,
                        l10n.t('security_focused'),
                        selectedDns,
                        (value) {
                          setDialogState(() {
                            selectedDns = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),

                // Action Buttons
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            foregroundColor: Colors.grey.shade700,
                          ),
                          child: Text(
                            l10n.t('cancel'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _dns = selectedDns;
                            });
                            _saveSettings();
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade600,
                            foregroundColor: Colors.white,
                            elevation: 4,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            shadowColor: Colors.blue.shade200,
                          ),
                          child: Text(
                            l10n.t('apply_dns'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDnsOptionDialog(
    String title,
    String description,
    IconData icon,
    Color color,
    String badge,
    String selectedDns,
    ValueChanged<String> onChanged,
  ) {
    final isSelected = selectedDns == title;

    return GestureDetector(
      onTap: () {
        onChanged(title);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade600,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: isSelected ? color : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 11,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Radio Button
            Radio<String>(
              value: title,
              groupValue: selectedDns,
              onChanged: (value) {
                onChanged(value!);
              },
              activeColor: color,
            ),
          ],
        ),
      ),
    );
  }

  void _showSplitTunnelingDialog() {
    List<String> selectedApps = List.from(_selectedApps);
    String searchQuery = '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog.fullscreen(
          backgroundColor: Colors.white,
          child: SafeArea(
            child: Column(
              children: [
                // Full Screen Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.orange.shade50, Colors.orange.shade100],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Top Row with Close and Title
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.close,
                                color: Colors.grey.shade700,
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.t('split_tunneling'),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.t('select_apps_vpn'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _isLoadingApps
                                ? null
                                : () async {
                                    await _refreshAppsList();
                                    setDialogState(() {});
                                  },
                            icon: _isLoadingApps
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.refresh,
                                      color: Colors.orange.shade700,
                                      size: 20,
                                    ),
                                  ),
                            tooltip: l10n.t('refresh_apps_list'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Enhanced Search Bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search,
                              color: Colors.grey.shade600,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                decoration: InputDecoration(
                                  hintText: l10n.t('search_apps'),
                                  hintStyle: TextStyle(
                                    color: Colors.grey.shade500,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                                onChanged: (value) {
                                  setDialogState(() {
                                    searchQuery = value.toLowerCase();
                                  });
                                },
                              ),
                            ),
                            if (searchQuery.isNotEmpty)
                              IconButton(
                                onPressed: () {
                                  setDialogState(() {
                                    searchQuery = '';
                                  });
                                },
                                icon: Icon(
                                  Icons.clear,
                                  color: Colors.grey.shade600,
                                  size: 20,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Apps List with Full Screen Layout
                Expanded(
                  child: _isLoadingApps
                      ? Container(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.orange.shade600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.t('loading_installed_apps'),
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _availableApps.isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Icon(
                                  Icons.apps,
                                  size: 48,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.t('no_apps_found'),
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.t('try_refreshing_list'),
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: _availableApps.where((app) {
                            if (searchQuery.isEmpty) return true;
                            final name = (app['name'] ?? '')
                                .toString()
                                .toLowerCase();
                            final package = (app['package'] ?? '')
                                .toString()
                                .toLowerCase();
                            return name.contains(searchQuery) ||
                                package.contains(searchQuery);
                          }).length,
                          itemBuilder: (context, index) {
                            final filteredApps = _availableApps.where((app) {
                              if (searchQuery.isEmpty) return true;
                              final name = (app['name'] ?? '')
                                  .toString()
                                  .toLowerCase();
                              final package = (app['package'] ?? '')
                                  .toString()
                                  .toLowerCase();
                              return name.contains(searchQuery) ||
                                  package.contains(searchQuery);
                            }).toList();

                            final app = filteredApps[index];
                            final isSelected = selectedApps.contains(
                              app['package'],
                            );

                            return _buildEnhancedAppListItem(app, isSelected, (
                              value,
                            ) {
                              setDialogState(() {
                                if (value == true) {
                                  selectedApps.add(app['package']);
                                } else {
                                  selectedApps.remove(app['package']);
                                }
                              });
                            });
                          },
                        ),
                ),

                // Full Screen Action Buttons
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Selection counter
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${selectedApps.length} ${l10n.t('apps_selected')}',
                          style: TextStyle(
                            color: Colors.orange.shade700,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Action buttons in a responsive row
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                foregroundColor: Colors.grey.shade700,
                              ),
                              child: Text(
                                l10n.t('cancel'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _selectedApps = selectedApps;
                                  // Automatically turn on split tunneling if apps are selected
                                  if (selectedApps.isNotEmpty) {
                                    _splitTunneling = true;
                                  } else {
                                    // Turn off split tunneling if no apps are selected
                                    _splitTunneling = false;
                                  }
                                });
                                _saveSettings();
                                Navigator.pop(context);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange.shade600,
                                foregroundColor: Colors.white,
                                elevation: 4,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                shadowColor: Colors.orange.shade200,
                              ),
                              child: Text(
                                l10n.t('save_selection'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEnhancedAppListItem(
    Map<String, dynamic> app,
    bool isSelected,
    ValueChanged<bool?> onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? Colors.orange.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? Colors.orange.shade300 : Colors.grey.shade200,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? Colors.orange.shade100
                : Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!isSelected),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Enhanced App Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.orange.shade200
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? Colors.orange.shade200
                            : Colors.grey.shade200,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.android,
                    color: isSelected
                        ? Colors.orange.shade700
                        : Colors.grey.shade600,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),

                // Enhanced App Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app['name'] ?? 'Unknown App',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected
                              ? Colors.orange.shade700
                              : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        app['package'] ?? '',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Enhanced Checkbox
                Container(
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.orange.shade600 : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? Colors.orange.shade600
                          : Colors.grey.shade300,
                      width: 2,
                    ),
                  ),
                  child: Checkbox(
                    value: isSelected,
                    onChanged: onChanged,
                    activeColor: Colors.orange.shade600,
                    checkColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.t('clear_app_data')),
        content: Text(l10n.t('clear_data_warning')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.t('cancel')),
          ),
          TextButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              setState(() {
                _autoConnect = false;
                _killSwitch = true;
                _notifications = true;
                _splitTunneling = false;
                _dns = 'Automatic';
                _selectedApps = [];
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.t('app_data_cleared'))),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(l10n.t('clear_all')),
          ),
        ],
      ),
    );
  }

  void _showPrivacyPolicy() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'My VPN Privacy Policy',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 12),
              Text(
                'Last updated: December 2024\n\n'
                '1. Information We Collect\n'
                '• Connection logs (temporarily)\n'
                '• App usage statistics\n'
                '• Device information\n\n'
                '2. How We Use Information\n'
                '• Provide VPN services\n'
                '• Improve app performance\n'
                '• Customer support\n\n'
                '3. Data Protection\n'
                '• We do not log your browsing activity\n'
                '• All data is encrypted\n'
                '• We comply with GDPR\n\n'
                '4. Third-Party Services\n'
                '• We use trusted analytics services\n'
                '• Payment processing through secure providers\n\n'
                'For more information, visit our website.',
                style: TextStyle(fontSize: 14, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () async {
              // URL launcher temporarily disabled for Windows build
              // const url = 'https://foxvpn.com/privacy';
              // if (await canLaunchUrl(Uri.parse(url))) {
              //   await launchUrl(Uri.parse(url));
              // }
            },
            child: const Text('Visit Website'),
          ),
        ],
      ),
    );
  }

  void _showTermsOfService() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terms of Service'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'FoxVPN Terms of Service',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 12),
              Text(
                'Last updated: December 2024\n\n'
                '1. Service Description\n'
                'My VPN provides VPN services for secure internet browsing.\n\n'
                '2. User Responsibilities\n'
                '• Use the service legally\n'
                '• Do not abuse the service\n'
                '• Keep credentials secure\n\n'
                '3. Service Limitations\n'
                '• No guarantee of 100% uptime\n'
                '• Speed may vary by location\n'
                '• Some services may be blocked\n\n'
                '4. Payment Terms\n'
                '• Subscription-based billing\n'
                '• Auto-renewal unless cancelled\n'
                '• No refunds for partial months\n\n'
                '5. Termination\n'
                '• We may terminate for violations\n'
                '• Users may cancel anytime\n\n'
                'For complete terms, visit our website.',
                style: TextStyle(fontSize: 14, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () async {
              // URL launcher temporarily disabled for Windows build
              // const url = 'https://foxvpn.com/terms';
              // if (await canLaunchUrl(Uri.parse(url))) {
              //   await launchUrl(Uri.parse(url));
              // }
            },
            child: const Text('Visit Website'),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalSettings() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Minimal header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, size: 22),
                    color: Colors.grey.shade700,
                  ),
                  Text(
                    l10n.t('settings'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  const SizedBox(height: 8),
                  _buildMinimalSettingItem(
                    l10n.t('auto_connect'),
                    l10n.t('auto_connect_desc'),
                    Icons.bolt,
                    trailing: Switch(
                      value: _autoConnect,
                      onChanged: (value) {
                        setState(() => _autoConnect = value);
                        _saveSettings();
                      },
                      activeColor: Colors.blue.shade600,
                    ),
                  ),
                  _buildMinimalSettingItem(
                    l10n.t('kill_switch'),
                    l10n.t('kill_switch_desc'),
                    Icons.security,
                    trailing: Switch(
                      value: _killSwitch,
                      onChanged: (value) {
                        setState(() => _killSwitch = value);
                        _saveSettings();
                      },
                      activeColor: Colors.blue.shade600,
                    ),
                  ),
                  _buildMinimalSettingItem(
                    l10n.t('notifications'),
                    l10n.t('notification_desc'),
                    Icons.notifications,
                    trailing: Switch(
                      value: _notifications,
                      onChanged: (value) {
                        setState(() => _notifications = value);
                        _saveSettings();
                      },
                      activeColor: Colors.blue.shade600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildMinimalSectionTitle(l10n.t('network')),
                  _buildMinimalSettingItem(
                    l10n.t('dns_server'),
                    _dns,
                    Icons.dns,
                    onTap: _showDnsSelectionDialog,
                  ),
                  _buildMinimalSettingItem(
                    l10n.t('split_tunneling'),
                    _splitTunneling
                        ? '${_selectedApps.length} ${l10n.t('apps_selected')}'
                        : l10n.t('not_configured'),
                    Icons.apps,
                    onTap: _showSplitTunnelingDialog,
                  ),
                  const SizedBox(height: 16),
                  _buildMinimalSectionTitle(l10n.t('language')),
                  _buildMinimalLanguageSelector(),
                  const SizedBox(height: 16),
                  _buildMinimalSectionTitle(l10n.t('app_theme')),
                  _buildMinimalThemeSelector(),
                  const SizedBox(height: 16),
                  _buildMinimalSectionTitle(l10n.t('about')),
                  _buildMinimalSettingItem(
                    l10n.t('version'),
                    '1.0.0',
                    Icons.info,
                  ),
                  _buildMinimalSettingItem(
                    l10n.t('privacy_policy'),
                    l10n.t('privacy_policy_desc'),
                    Icons.privacy_tip,
                    onTap: _showPrivacyPolicy,
                  ),
                  _buildMinimalSettingItem(
                    l10n.t('terms_service'),
                    l10n.t('terms_service_desc'),
                    Icons.description,
                    onTap: _showTermsOfService,
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildMinimalSettingItem(
    String title,
    String subtitle,
    IconData icon, {
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.blue.shade600, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        ),
        trailing:
            trailing ??
            (onTap != null
                ? Icon(
                    Icons.chevron_right,
                    color: Colors.grey.shade400,
                    size: 20,
                  )
                : null),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }

  Widget _buildMinimalLanguageSelector() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          _buildMinimalLanguageOption(
            l10n.t('language_english'),
            'English',
            'en',
            Icons.language,
            Colors.blue,
            languageProvider,
          ),
          const SizedBox(height: 8),
          _buildMinimalLanguageOption(
            l10n.t('language_farsi'),
            'فارسی',
            'fa',
            Icons.language,
            Colors.green,
            languageProvider,
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalThemeSelector() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          _buildMinimalThemeOption(
            l10n.t('theme_current'),
            l10n.t('theme_current_desc'),
            'current',
            Icons.map,
            Colors.blue,
          ),
          const SizedBox(height: 8),
          _buildMinimalThemeOption(
            l10n.t('theme_simple'),
            l10n.t('theme_simple_desc'),
            'simple',
            Icons.touch_app,
            Colors.green,
          ),
          const SizedBox(height: 8),
          _buildMinimalThemeOption(
            l10n.t('theme_minimal'),
            l10n.t('theme_minimal_desc'),
            'minimal',
            Icons.radio_button_checked,
            Colors.purple,
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalThemeOption(
    String title,
    String description,
    String value,
    IconData icon,
    Color color,
  ) {
    final isSelected = _appTheme == value;
    return GestureDetector(
      onTap: () async {
        setState(() => _appTheme = value);
        await _navigateToHomeWithTheme();
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? (color == Colors.blue
                    ? Colors.blue.shade50
                    : color == Colors.green
                    ? Colors.green.shade50
                    : Colors.purple.shade50)
              : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (color == Colors.blue
                      ? Colors.blue.shade300
                      : color == Colors.green
                      ? Colors.green.shade300
                      : Colors.purple.shade300)
                : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade600,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? (color == Colors.blue
                                ? Colors.blue.shade700
                                : color == Colors.green
                                ? Colors.green.shade700
                                : Colors.purple.shade700)
                          : Colors.black87,
                    ),
                  ),
                  Text(
                    description,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: color == Colors.blue
                    ? Colors.blue.shade600
                    : color == Colors.green
                    ? Colors.green.shade600
                    : Colors.purple.shade600,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalLanguageOption(
    String title,
    String nativeName,
    String languageCode,
    IconData icon,
    Color color,
    LanguageProvider languageProvider,
  ) {
    final isSelected = languageProvider.locale.languageCode == languageCode;

    return GestureDetector(
      onTap: () {
        if (languageCode == 'en') {
          languageProvider.setEnglish();
        } else if (languageCode == 'fa') {
          languageProvider.setFarsi();
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? (color == Colors.blue
                    ? Colors.blue.shade50
                    : Colors.green.shade50)
              : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (color == Colors.blue
                      ? Colors.blue.shade300
                      : Colors.green.shade300)
                : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade600,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.black87 : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nativeName,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle, color: color, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // Minimal theme version
    if (_appTheme == 'minimal') {
      return _buildMinimalSettings();
    }

    // Current/Simple theme version (shared)
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          l10n.t('settings'),
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        centerTitle: false,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.grey.shade50],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            const SizedBox(height: 16),

            // Connection Settings
            _buildSection(l10n.t('connection'), [
              _buildSwitchTile(
                l10n.t('auto_connect'),
                l10n.t('auto_connect_desc'),
                _autoConnect,
                (value) {
                  setState(() => _autoConnect = value);
                  _saveSettings();
                },
              ),
              _buildSwitchTile(
                l10n.t('kill_switch'),
                l10n.t('kill_switch_desc'),
                _killSwitch,
                (value) async {
                  setState(() => _killSwitch = value);
                  _saveSettings();
                },
              ),
              // Kill Switch Description
              if (_killSwitch)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200, width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.security,
                        color: Colors.red.shade600,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.t('kill_switch_active'),
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ]),

            // Network Settings
            _buildSection(l10n.t('network'), [
              _buildActionTile(
                l10n.t('dns_server'),
                '${l10n.t('choose_dns_server')}: $_dns',
                Icons.dns,
                onTap: _showDnsSelectionDialog,
              ),
              // Split Tunneling Section with Two Buttons
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.grey.shade100,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.apps,
                              color: Colors.orange.shade700,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.t('split_tunneling'),
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _splitTunneling
                                      ? '${_selectedApps.length} ${l10n.t('apps_using_vpn')}'
                                      : _selectedApps.isNotEmpty
                                      ? '${_selectedApps.length} ${l10n.t('apps_ready')}'
                                      : l10n.t('no_apps_selected'),
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Status Badge
                          if (_splitTunneling)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.shade100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                l10n.t('active'),
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          else if (_selectedApps.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                l10n.t('ready'),
                                style: TextStyle(
                                  color: Colors.orange.shade700,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Two Buttons Row
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          // Enable/Disable Button
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _selectedApps.isNotEmpty
                                  ? () {
                                      setState(
                                        () =>
                                            _splitTunneling = !_splitTunneling,
                                      );
                                      _saveSettings();
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _splitTunneling
                                    ? Colors.red.shade600
                                    : Colors.green.shade600,
                                foregroundColor: Colors.white,
                                elevation: 2,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                _splitTunneling
                                    ? l10n.t('disable')
                                    : l10n.t('enable'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Manage Apps Button
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _showSplitTunnelingDialog(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.orange.shade700,
                                side: BorderSide(color: Colors.orange.shade300),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                l10n.t('manage_apps'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ]),

            // App Settings
            _buildSection(l10n.t('app'), [
              _buildSwitchTile(
                l10n.t('notifications'),
                l10n.t('notifications_desc'),
                _notifications,
                (value) {
                  setState(() => _notifications = value);
                  _saveSettings();
                },
              ),

              _buildActionTile(
                l10n.t('clear_app_data'),
                l10n.t('remove_saved_data'),
                Icons.delete_forever,
                onTap: _showClearDataDialog,
              ),
            ]),

            // Language Settings
            _buildSection(l10n.t('language'), [_buildLanguageSelector()]),

            // Theme Settings
            _buildSection(l10n.t('theme'), [_buildThemeSelector()]),

            // About
            _buildSection(l10n.t('about'), [
              _buildInfoTile(l10n.t('version'), '1.0.0', Icons.info),
              _buildActionTile(
                l10n.t('privacy_policy'),
                l10n.t('privacy_policy'),
                Icons.privacy_tip,
                onTap: _showPrivacyPolicy,
              ),
              _buildActionTile(
                l10n.t('terms_of_service'),
                l10n.t('terms_of_service'),
                Icons.description,
                onTap: _showTermsOfService,
              ),
            ]),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 12),
          child: Text(
            title,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(children: children),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildSwitchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade100, width: 1),
        ),
      ),
      child: SwitchListTile(
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        value: value,
        onChanged: onChanged,
        activeColor: Colors.blue.shade600,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      ),
    );
  }

  Widget _buildActionTile(
    String title,
    String subtitle,
    IconData icon, {
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade100, width: 1),
        ),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.grey.shade700, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        trailing:
            trailing ??
            Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      ),
    );
  }

  Widget _buildInfoTile(String title, String subtitle, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade100, width: 1),
        ),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.blue.shade600, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      ),
    );
  }

  Widget _buildLanguageSelector() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.language,
                  color: Colors.blue.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('language'),
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.t('select_language'),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Language Options
          _buildLanguageOption(
            l10n.t('language_english'),
            'English',
            Icons.language,
            Colors.blue,
            'en',
            languageProvider,
          ),
          const SizedBox(height: 12),
          _buildLanguageOption(
            l10n.t('language_farsi'),
            'فارسی',
            Icons.language,
            Colors.green,
            'fa',
            languageProvider,
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageOption(
    String title,
    String nativeName,
    IconData icon,
    Color color,
    String languageCode,
    LanguageProvider languageProvider,
  ) {
    final isSelected = languageProvider.locale.languageCode == languageCode;

    return GestureDetector(
      onTap: () async {
        if (!isSelected) {
          if (languageCode == 'en') {
            await languageProvider.setEnglish();
          } else if (languageCode == 'fa') {
            await languageProvider.setFarsi();
          }

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Language changed to $nativeName'),
                duration: const Duration(seconds: 2),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nativeName,
                    style: TextStyle(
                      color: Colors.black87,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      fontSize: 15,
                    ),
                  ),
                  if (title != nativeName) ...[
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle, color: color, size: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeSelector() {
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.purple.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.palette,
                  color: Colors.purple.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('theme'),
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _appTheme == 'current'
                          ? l10n.t('theme_current_desc')
                          : _appTheme == 'simple'
                          ? l10n.t('theme_simple_desc')
                          : l10n.t('theme_minimal_desc'),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Theme Options
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: (MediaQuery.of(context).size.width - 64) / 2,
                child: _buildThemeOption(
                  l10n.t('theme_current'),
                  l10n.t('theme_current_desc'),
                  Icons.map,
                  Colors.blue,
                  'current',
                ),
              ),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 64) / 2,
                child: _buildThemeOption(
                  l10n.t('theme_simple'),
                  l10n.t('theme_simple_desc'),
                  Icons.touch_app,
                  Colors.green,
                  'simple',
                ),
              ),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 64) / 2,
                child: _buildThemeOption(
                  l10n.t('theme_minimal'),
                  l10n.t('theme_minimal_desc'),
                  Icons.radio_button_checked,
                  Colors.purple,
                  'minimal',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption(
    String title,
    String description,
    IconData icon,
    Color color,
    String value,
  ) {
    final isSelected = _appTheme == value;

    return GestureDetector(
      onTap: () async {
        setState(() {
          _appTheme = value;
        });
        await _navigateToHomeWithTheme();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected ? color : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey.shade600,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? color : Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            if (isSelected)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.t('selected'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

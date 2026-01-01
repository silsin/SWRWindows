import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lottie/lottie.dart' as lottie;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:mega_vpn/providers/vpn_provider.dart';
import 'package:mega_vpn/providers/auth_provider.dart';
import 'package:mega_vpn/screens/settings_screen.dart';
import 'package:mega_vpn/screens/profile_screen.dart';
import 'package:mega_vpn/screens/notification_screen.dart';
// import 'package:fox_vpn/screens/virtual_travel_screen.dart'; // HIDDEN
// import 'package:fox_vpn/screens/store_screen.dart'; // HIDDEN
// import 'package:fox_vpn/screens/credentials_management_screen.dart'; // HIDDEN
import '../services/api_service.dart'; // Keeping for now if minimal parts use it, but aim to remove
import '../providers/session_provider.dart';
import '../providers/servers_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/protocol_provider.dart';
import '../core/models/server/server.dart';
import '../core/models/server/protocol.dart';
import '../services/vpn_manager.dart';
import '../services/location_service.dart';
import '../services/ping_service.dart';
import '../services/vpn_protocols/vpn_protocol_manager.dart';
import '../widgets/bottom_navigation_widget.dart';
import '../config/environment_config.dart';
import '../l10n/app_localizations.dart';
import 'dart:math' as math;

// Top-level function for isolate computation
LatLng? _computeCoordinatesIsolate(Map<String, dynamic> params) {
  final location = params['location'] as String;
  final serverData = params['serverData'] as Map<String, dynamic>?;

  if (location.isEmpty) return null;

  // Extract country from location for proper grouping
  final country = _extractCountryFromLocationIsolate(location);

  LatLng? coordinates;

  // First priority: Use real coordinates from server data if available
  if (serverData != null) {
    final lat = serverData['Lat'];
    final lng = serverData['Lng'];

    if (lat != null && lng != null) {
      final latitude = double.tryParse(lat.toString());
      final longitude = double.tryParse(lng.toString());

      if (latitude != null &&
          longitude != null &&
          latitude >= -90 &&
          latitude <= 90 &&
          longitude >= -180 &&
          longitude <= 180) {
        coordinates = LatLng(latitude, longitude);
      }
    }
  }

  // Fallback: Use predefined coordinates for known countries
  if (coordinates == null) {
    coordinates = _getKnownLocationCoordinatesIsolate(country);
    coordinates ??= _getKnownLocationCoordinatesIsolate(location);
  }

  return coordinates;
}

// Helper function for isolate
String _extractCountryFromLocationIsolate(String location) {
  final locationLower = location.toLowerCase().trim();

  // Country mappings
  final countryMappings = {
    'united-states': 'United States',
    'united-kingdom': 'United Kingdom',
    'united states': 'United States',
    'united kingdom': 'United Kingdom',
    'usa': 'United States',
    'us': 'United States',
    'uk': 'United Kingdom',
    'germany': 'Germany',
    'france': 'France',
    'netherlands': 'Netherlands',
    'turkey': 'Turkey',
    'poland': 'Poland',
    'ukraine': 'Ukraine',
    'bulgaria': 'Bulgaria',
    'japan': 'Japan',
  };

  return countryMappings[locationLower] ?? location;
}

// Helper function for isolate
LatLng? _getKnownLocationCoordinatesIsolate(String location) {
  final locationLower = location.toLowerCase().trim();

  final knownLocations = {
    // Major countries
    'united states': LatLng(39.8283, -98.5795),
    'united kingdom': LatLng(55.3781, -3.4360),
    'germany': LatLng(51.1657, 10.4515),
    'france': LatLng(46.2276, 2.2137),
    'netherlands': LatLng(52.1326, 5.2913),
    'turkey': LatLng(39.9334, 32.8597),
    'poland': LatLng(51.9194, 19.1451),
    'ukraine': LatLng(48.3794, 31.1656),
    'bulgaria': LatLng(42.7339, 25.4858),
    'japan': LatLng(36.2048, 138.2529),
  };

  return knownLocations[locationLower];
}

// Server cluster class for advanced marker clustering
class ServerCluster {
  final LatLng center;
  final List<Server> servers;

  ServerCluster({required this.center, required this.servers});

  int get count => servers.length;

  // Get average ping for cluster using real ping results
  double getAveragePing(Map<String, PingResult> pingResults) {
    final validPings = <double>[];

    for (final server in servers) {
      final serverId = server.id;

      // First priority: Use real measured ping data
      if (pingResults.containsKey(serverId)) {
        final pingResult = pingResults[serverId]!;
        if (pingResult.isSuccess && pingResult.latency > 0) {
          validPings.add(pingResult.latency.toDouble());
          continue;
        }
      }

      // Fallback: Use API ping data if available
      if (server.latency > 0) {
        validPings.add(server.latency.toDouble());
      }
    }

    final average = validPings.isEmpty
        ? 0.0
        : validPings.reduce((a, b) => a + b) / validPings.length;

    return average;
  }

  // Get average ping display string
  String getAveragePingDisplay(Map<String, PingResult> pingResults) {
    final avgPing = getAveragePing(pingResults);
    if (avgPing <= 0) return 'N/A';
    return '${avgPing.round()}ms';
  }

  // Get best server in cluster (lowest ping)
  Server getBestServer(Map<String, PingResult> pingResults) {
    return servers.reduce((a, b) {
      double getPingValue(Server server) {
        final serverId = server.id;

        // First priority: Use real measured ping data
        if (pingResults.containsKey(serverId)) {
          final pingResult = pingResults[serverId]!;
          if (pingResult.isSuccess && pingResult.latency > 0) {
            return pingResult.latency.toDouble();
          }
        }

        // Fallback: Use API ping data
        if (server.latency > 0) return server.latency.toDouble();
        return 999.0;
      }

      final aPing = getPingValue(a);
      final bPing = getPingValue(b);
      return aPing <= bPing ? a : b;
    });
  }
}

class HomeScreen extends StatefulWidget {
  final String? initialTheme;

  const HomeScreen({super.key, this.initialTheme});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// NOTE: This class now supports theme variants through separate wrapper files:
// - HomeScreen() = Current/Main theme (default)
// - HomeScreenSimple() = Simple theme
// - HomeScreenMinimal() = Minimal theme

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  bool _isConnected = false;
  String _selectedServer = 'Select server';
  bool _isLoading = false;
  int _currentScreenIndex =
      0; // 0: Home, 1: Settings, 2: Profile, 3: Notifications

  // CloudIOS data
  bool _dataLoading = false;
  String? _loadError;
  List<Server> _servers = [];
  List<Server> _filteredServers = [];
  Server? _selectedServerData;
  String _serverQuery = '';
  // String _selectedProtocol = 'OpenVPN'; // Replaced by Protocol enum usage
  Protocol _selectedProtocol = Protocol.openvpn;

  // Map markers for servers
  List<Marker> _serverMarkers = [];

  // Map controller for programmatic control
  final MapController _mapController = MapController();
  bool _isMapInitialized = false;

  // Simplified map configuration
  final String _selectedTileLayer = 'openstreetmap';

  // Helper method to safely use map controller
  void _safeMapMove(LatLng point, double zoom) {
    try {
      if (_isMapInitialized && _mapController.camera != null) {
        _mapController.move(point, zoom);
      }
    } catch (e) {
      // Silently ignore map controller errors
    }
  }

  // Performance optimization variables
  Timer? _debounceTimer;
  static const Duration _debounceDelay = Duration(milliseconds: 300);

  // Caching variables for performance
  String _lastQuery = '';
  String _lastProtocol = '';
  bool _lastFavoritesOnly = false;
  List<Server> _cachedResult = [];
  final Map<String, LatLng> _coordinateCache = <String, LatLng>{};

  // Background coordinate processing
  final Map<String, Future<LatLng?>> _coordinateComputations = {};
  final bool _isProcessingCoordinates = false;

  // Favorites view state
  bool _showFavoritesOnly = false;

  // Server info overlay state
  // Map overlay state
  Server? _selectedMarkerServer;
  LatLng? _selectedMarkerPosition;

  // Location service
  final LocationService _locationService = LocationService();
  LatLng? _userLocation;
  bool _isGettingLocation = false;
  String? _userLocationName;

  // Ping service
  final PingService _pingService = PingService();
  final Map<String, PingResult> _pingResults = {};
  bool _isPingingServers = false;

  // Kill Switch state
  bool _killSwitchEnabled = false;

  // Theme state
  String _appTheme = 'current';

  // Animation controllers for markers (bubble animations removed for performance)
  final Map<String, AnimationController> _markerControllers = {};
  final Map<String, Animation<double>> _markerAnimations = {};

  // Animation controllers for line colors
  late AnimationController _lineColorController;
  late Animation<Color?> _selectedLineColorAnimation;
  Color _currentSelectedLineColor = Colors.red;
  Color _targetSelectedLineColor = Colors.red;
  final Map<String, Animation<double>> _markerPulseAnimations = {};
  final Map<String, AnimationController> _markerPingControllers = {};
  final Map<String, Animation<double>> _markerPingAnimations = {};

  // Get user's current location and center map
  Future<void> _getUserCurrentLocation() async {
    // Skip location features in minimal theme (no map widget)
    if (_appTheme == 'minimal') return;

    setState(() {
      _isGettingLocation = true;
    });

    try {
      final location = await _locationService.getCurrentLocation();

      if (location != null && mounted) {
        setState(() {
          _userLocation = location;
        });

        // Store location for future use (like disconnect animation)
        await _storeUserLocation(location);

        // Center map on user's location with fixed zoom level
        _safeMapMove(location, 2.0);

        // Get location name with timeout
        try {
          final locationName = await _locationService
              .getLocationName(location)
              .timeout(const Duration(seconds: 3));
          if (locationName != null && mounted) {
            setState(() {
              _userLocationName = locationName;
            });
          }
        } catch (e) {
          // Set a simple fallback name
          if (mounted) {
            setState(() {
              _userLocationName = 'Current Location';
            });
          }
        }

        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Location found: ${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        // Show error message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Failed to get location - location service returned null',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Show error message - handle both themes
      if (mounted) {
        if (_appTheme == 'simple') {
          // For simple theme, we can't use ScaffoldMessenger, so just log the error
          print('Location error: ${e.toString()}');
        } else {
          // For current theme, use ScaffoldMessenger
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${l10n.t('location_error')}: ${e.toString()}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  // Move map to user location (used after VPN disconnect)
  Future<void> _moveMapToUserLocation() async {
    try {
      // If we already have user location, just move the map
      if (_userLocation != null) {
        _safeMapMove(_userLocation!, 2.0);
        return;
      }

      // If we don't have user location, get it first
      final location = await _locationService.getCurrentLocation();
      if (location != null && mounted) {
        setState(() {
          _userLocation = location;
        });

        // Center map on user's location with fixed zoom level
        _safeMapMove(location, 2.0);

        // Get location name in background (don't wait for it)
        _locationService
            .getLocationName(location)
            .timeout(const Duration(seconds: 3))
            .then((locationName) {
              if (locationName != null && mounted) {
                setState(() {
                  _userLocationName = locationName;
                });
              }
            })
            .catchError((e) {
              if (mounted) {
                setState(() {
                  _userLocationName = 'Current Location';
                });
              }
            });
      }
    } catch (e) {
      // Fallback to default location if user location fails
      _safeMapMove(const LatLng(-6.2088, 106.8456), 2.0); // Jakarta, Indonesia
    }
  }

  Future<void> _toggleConnection() async {
    // Toggle via VPNProvider where possible
    final vpn = Provider.of<VPNProvider>(context, listen: false);

    if (vpn.isConnected) {
      await _disconnectFromCurrent();
      return;
    }

    if (_selectedServerData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              Text(l10n.t('select_server_first')),
            ],
          ),
          backgroundColor: Colors.blue,
          duration: Duration(seconds: 2),
        ),
      );
      _showServerSelection();
      return;
    }

    _connectSelected();
  }

  Future<void> _showServerSelection() async {
    if (!_dataLoading && _servers.isEmpty) {
      await _fetchServers();
    }
    // Ensure filtered servers are up to date
    setState(() {
      _filteredServers = _getFilteredServers();
    });

    // Use different server selection based on theme
    if (_appTheme == 'minimal') {
      await _showMinimalServerSelection();
    } else if (_appTheme == 'simple') {
      await _showSimpleServerSelection();
    } else {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => StatefulBuilder(
          builder: (context, modalSetState) =>
              _buildDynamicServerSelectionSheet(modalSetState),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();

    // Set initial theme from splash screen
    if (widget.initialTheme != null) {
      _appTheme = widget.initialTheme!;
    }

    // Initialize line color animation controller
    _lineColorController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _selectedLineColorAnimation =
        ColorTween(
          begin: _currentSelectedLineColor,
          end: _targetSelectedLineColor,
        ).animate(
          CurvedAnimation(
            parent: _lineColorController,
            curve: Curves.easeInOut,
          ),
        );

    // Bubble animation removed for better performance and user experience

    // Delay heavy operations to reduce main thread load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStoredUserLocation();
      _fetchServers();
      context.read<FavoritesProvider>().loadFavorites(); // Load favorites
      // Delay auto-connect to ensure servers are loaded first
      Future.delayed(const Duration(seconds: 3), () {
        _checkAutoConnect();
      });
      _getUserCurrentLocation();
      _loadKillSwitchStatus();
      _loadLastSelectedServerAndProtocol();

      // Listen to VPN provider state changes
      final vpn = Provider.of<VPNProvider>(context, listen: false);
      vpn.addListener(_onVpnStateChanged);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Theme is already loaded from splash screen, no need to reload
  }

  void _onVpnStateChanged() {
    if (mounted) {
      final vpn = Provider.of<VPNProvider>(context, listen: false);

      // Bubble animation removed - using modern pulse-based system instead

      final newConnectionState = vpn.isConnected;
      final newStatus = vpn.status;
      final newConnection = vpn.currentConnection;

      // Animate line color change based on VPN status
      _animateLineColorChange(vpn);

      // Update connection state
      if (_isConnected != newConnectionState) {
        // MOVE MAP BACK TO USER LOCATION WHEN DISCONNECTED
        if (_isConnected == true && newConnectionState == false) {
          if (_userLocation != null) {
            _safeMapMove(_userLocation!, 2.5);
          } else {
            _safeMapMove(const LatLng(-6.2088, 106.8456), 2.5);
          }
        }

        setState(() {
          _isConnected = newConnectionState;
        });
      }

      // Handle specific status changes
      switch (newStatus) {
        case VpnStatus.connecting:
          if (!_isLoading) {
            setState(() => _isLoading = true);
          }
          break;
        case VpnStatus.connected:
          // Reset loading state when connected
          if (_isLoading) {
            setState(() => _isLoading = false);
          }
          break;
        case VpnStatus.disconnecting:
          // Reset loading state when disconnecting starts
          if (_isLoading) {
            setState(() => _isLoading = false);
          }
          // Force UI update to ensure button becomes responsive
          setState(() {});
          break;
        case VpnStatus.disconnected:
          // Reset loading state when disconnected
          if (_isLoading) {
            setState(() => _isLoading = false);
          }
          // Move map back to user location after disconnection
          _moveMapToUserLocation();
          // Force UI update to ensure button becomes responsive
          setState(() {});
          break;
        case VpnStatus.error:
          // Reset loading state when error occurs (like timeout)
          if (_isLoading) {
            setState(() => _isLoading = false);
          }
          // Force UI update to ensure button becomes responsive
          setState(() {});
          break;
        case VpnStatus.reconnecting:
          if (!_isLoading) {
            setState(() => _isLoading = true);
          }
          break;
      }
    }
  }

  Future<void> _loadKillSwitchStatus() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _killSwitchEnabled = prefs.getBool('killSwitch') ?? false;
    });
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final theme = prefs.getString('appTheme') ?? 'current';
    if (mounted && _appTheme != theme) {
      setState(() {
        _appTheme = theme;
      });
    }
  }

  // Animate line color changes
  void _animateLineColorChange(VPNProvider vpn) {
    Color newTargetColor;

    if (vpn.isConnected) {
      newTargetColor = Colors.green;
    } else if (vpn.isConnecting) {
      newTargetColor = Colors.orange;
    } else {
      newTargetColor = Colors.red;
    }

    if (newTargetColor != _targetSelectedLineColor) {
      _currentSelectedLineColor = _targetSelectedLineColor;
      _targetSelectedLineColor = newTargetColor;

      _selectedLineColorAnimation =
          ColorTween(
            begin: _currentSelectedLineColor,
            end: _targetSelectedLineColor,
          ).animate(
            CurvedAnimation(
              parent: _lineColorController,
              curve: Curves.easeInOut,
            ),
          );

      _lineColorController.reset();
      _lineColorController.forward();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();

    // Stop background ping service
    PingService().stopBackgroundPing();

    // Cancel all background coordinate computations
    _coordinateComputations.clear();

    // Remove VPN provider listener
    try {
      final vpn = Provider.of<VPNProvider>(context, listen: false);
      vpn.removeListener(_onVpnStateChanged);
    } catch (e) {
      // Error removing VPN listener
    }

    // Dispose VPN protocol manager to prevent memory leaks
    try {
      final protocolManager = VPNProtocolManager();
      protocolManager.dispose();
    } catch (e) {
      // Error disposing VPN protocol manager
    }

    // Dispose line color animation controller
    _lineColorController.dispose();

    // Dispose bubble animation controller
    // _bubbleController.dispose(); // Removed - no longer using bubble controller

    // Dispose all animation controllers
    for (final controller in _markerControllers.values) {
      controller.dispose();
    }
    for (final controller in _markerPingControllers.values) {
      controller.dispose();
    }
    _markerControllers.clear();
    _markerAnimations.clear();
    _markerPulseAnimations.clear();
    _markerPingControllers.clear();
    _markerPingAnimations.clear();
    super.dispose();
  }

  /// Get formatted time ago string
  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
    } else {
      return 'Just now';
    }
  }

  void _filterServersByProtocol() {
    if (_servers.isEmpty) return;

    setState(() {
      _filteredServers = _getFilteredServers();
    });
  }

  Future<void> _fetchServers() async {
    setState(() {
      _dataLoading = true;
      _loadError = null;
    });
    try {
      final serversProvider = Provider.of<ServersProvider>(context, listen: false);
      await serversProvider.loadServers();

      setState(() {
        _servers = serversProvider.allServers;
        _filteredServers = serversProvider.servers;
      });
      print('Home Screen: Servers loaded into UI. Total: ${_servers.length}, Filtered: ${_filteredServers.length}');

      _updateServerMarkers();

      // Start pinging servers for real latency data
      _startPingingServers();

      // Auto-select best server for first-time users (after ping data is available)
      if (_selectedServerData == null) {
        // Wait a bit for ping results to come in, then select best server
        Timer(const Duration(seconds: 2), () {
          if (_selectedServerData == null && mounted) {
            _selectBestDefaultServer();
          }
        });
      }
    } catch (e) {
      setState(() {
        _loadError = e.toString();
      });
    } finally {
      setState(() {
        _dataLoading = false;
      });
        _checkAutoConnect();
      }
    }


  // Auto-connect functionality
  bool _autoConnectAttempted = false;

  Future<void> _checkAutoConnect() async {
    // Prevent multiple auto-connect attempts
    if (_autoConnectAttempted) {
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final autoConnect = prefs.getBool('autoConnect') ?? false;

      if (autoConnect) {
        _autoConnectAttempted = true; // Mark as attempted

        // Wait a bit for servers to load
        await Future.delayed(const Duration(seconds: 2));

        // Check if we have servers and a selected server
        if (_servers.isNotEmpty && _selectedServerData != null) {
          await _connectSelected();
        } else if (_servers.isNotEmpty) {
          // If no server is selected, select the best default server first

          _selectBestDefaultServer();

          // Wait a bit for server selection, then connect
          await Future.delayed(const Duration(milliseconds: 500));
          if (_selectedServerData != null) {
            await _connectSelected();
          }
        } else {
          // Retry after more time if servers aren't loaded yet
          await Future.delayed(const Duration(seconds: 3));
          if (_servers.isNotEmpty) {
            print(
              '🔍 Auto-connect debug: Retry - _servers.length = ${_servers.length}',
            );
            _selectBestDefaultServer();
            await Future.delayed(const Duration(milliseconds: 500));
            if (_selectedServerData != null) {
              await _connectSelected();
            }
          } else {
            print('❌ Auto-connect: Still no servers available after retry');
          }
        }
      }
    } catch (e) {
      print('❌ Error in auto-connect: $e');
      print('❌ Auto-connect stack trace: ${e.toString()}');
    }
  }

  Future<void> _connectSelected() async {
    print('🔍 _connectSelected() called');
    final vpn = Provider.of<VPNProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    if (_selectedServerData == null) {
      print('❌ _connectSelected(): _selectedServerData is null, returning');
      return;
    }

    // Check if already connected to the same server
    if (vpn.isConnected && vpn.currentConnection != null) {
      final currentServer = vpn.currentConnection!.name;

      if (currentServer == _selectedServer) {
        // Already connected to this server, disconnect
        await _disconnectFromCurrent();
        return;
      } else {
        // Connected to different server, disconnect first then connect to new one
        await _disconnectFromCurrent();
        // Continue with connection to new server
      }
    }

    // Check if currently connecting - allow user to cancel the connection
    if (vpn.isConnecting) {
      await _disconnectFromCurrent();
      return;
    }

    // Animate map to selected server location before connecting
    await _animateMapToServer();

    setState(() => _isLoading = true);

    try {
      if (_selectedServerData != null) {
        final vpn = Provider.of<VPNProvider>(context, listen: false);

        final s = _selectedServerData!;
        debugPrint(
          '🧩 [CONNECT_SELECTED] server selected: name=${_serverName(s)} protocol=$_selectedProtocol id=${s.id} hostname=${s.hostname} ip=${s.ipAddresses} gateway=${s.gateway} tunnel=${s.tunnel} type=${s.type} config=${(s.config ?? '').toString().isNotEmpty ? 'present(${(s.config ?? '').toString().length})' : 'empty'}',
        );
        debugPrint(
          '🧩 [CONNECT_SELECTED] server.toJson keys=${s.toJson().keys.toList()} protocolString=${_selectedProtocol.toString()}',
        );

        // Debug info
        print(
          'Connecting to server: ${_serverName(_selectedServerData!)} with protocol: $_selectedProtocol',
        );

        // Use type-safe connectWithServer method
        await vpn.connectWithServer(
          _selectedServerData!,
          _selectedProtocol,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a server first')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        // Show error dialog instead of SnackBar to avoid dialog context issues
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.t('connection_error')),
            content: Text('${l10n.t('failed_to_connect')}: ${e.toString()}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.t('ok')),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _disconnectFromCurrent() async {
    final vpn = Provider.of<VPNProvider>(context, listen: false);

    setState(() => _isLoading = true);

    try {
      // Show disconnection status (removed SnackBar to avoid dialog context issues)
      // Disconnection status will be shown through the UI state changes

      // If connecting, try force reset first
      if (vpn.isConnecting) {
        vpn.forceResetState();
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // Try normal disconnect
      await vpn.disconnect();

      // Wait for disconnection state to stabilize
      await Future.delayed(const Duration(milliseconds: 500));

      // Check if we're still connecting and try force disconnect if needed
      if (vpn.isConnecting || vpn.isConnected) {
        await Future.delayed(const Duration(seconds: 2));

        // Try disconnect again
        await vpn.disconnect();

        // Wait again for state to stabilize
        await Future.delayed(const Duration(milliseconds: 500));

        // Force state reset if still stuck
        if (vpn.isConnecting) {
          // Force reset the entire VPN state
          vpn.forceResetState();
        }
      }

      if (mounted) {
        // FORCE move map back to user location - NO ANIMATION, JUST MOVE
        if (_userLocation != null) {
          _safeMapMove(_userLocation!, 2.5);
        } else {
          _safeMapMove(const LatLng(-6.2088, 106.8456), 2.5);
        }

        // Small delay to ensure map moves
        await Future.delayed(const Duration(milliseconds: 100));

        setState(() => _isLoading = false);

        // Show success message after animation completes (removed SnackBar to avoid dialog context issues)
        // Success status will be shown through the UI state changes
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        // Show error dialog instead of SnackBar to avoid dialog context issues
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.t('disconnection_error')),
            content: Text('${l10n.t('failed_to_disconnect')}: ${e.toString()}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.t('ok')),
              ),
            ],
          ),
        );
      }
    }
  }

  void _navigateToScreen(int index) {
    setState(() {
      _currentScreenIndex = index;
    });
    // Refresh kill switch status when returning from settings
    if (index == 0) {
      _loadKillSwitchStatus();
      _loadTheme(); // Reload theme when returning to home screen
    }
  }

  Widget _getCurrentScreen() {
    switch (_currentScreenIndex) {
      case 0:
        return _buildHomeContent();
      case 1:
        return const SettingsScreen();
      case 2:
        return const ProfileScreen();
      case 3:
        return const NotificationScreen();
      default:
        return _buildHomeContent();
    }
  }

  Widget _buildHomeContent() {
    // Check theme and return appropriate content
    if (_appTheme == 'simple') {
      return _buildSimpleHomeContent();
    }

    return Stack(
      children: [
        // Simplified Map View with map overlay
        GestureDetector(
          onTap: () {
            // Close overlay when tapping on empty map area
            if (_selectedMarkerServer != null) {
              setState(() {
                _selectedMarkerServer = null;
                _selectedMarkerPosition = null;
              });
            }
          },
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(
                -6.2088,
                106.8456,
              ), // Jakarta, Indonesia
              initialZoom: 4, // Country/region level zoom
              maxZoom: 4, // Fixed zoom level - no zooming allowed
              minZoom: 4, // Fixed zoom level - no zooming allowed
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.drag, // Only allow dragging, no zooming
              ),
              onMapReady: () {
                _isMapInitialized = true;
              },
            ),
            children: [
              // Enhanced tile layer with multiple options
              _buildTileLayer(),
              // Connection path visualization
              if (_userLocation != null && _selectedServerData != null)
                _buildConnectionPath(),
              // Enhanced server markers
              if (_serverMarkers.isNotEmpty)
                MarkerLayer(markers: _serverMarkers),
              // Simple user location marker
              if (_userLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _userLocation!,
                      width: 20,
                      height: 20,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              // Map overlay for server info - positioned above marker
              if (_selectedMarkerServer != null &&
                  _selectedMarkerPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selectedMarkerPosition!,
                      width: 300,
                      height: 140,
                      child: Transform.translate(
                        offset: const Offset(
                          0,
                          -70,
                        ), // Move overlay above the marker
                        child: _buildMapOverlay(
                          _selectedMarkerServer!,
                          _selectedMarkerPosition!,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Enhanced Map Controls
        _buildMapControls(),

        // Simple Status Bar at top
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 8,
              bottom: 12,
              left: 16,
              right: 16,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // User greeting and connection info
                Expanded(
                  child: Consumer<AuthProvider>(
                    builder: (context, authProvider, child) {
                      final user = authProvider.user;
                      final username =
                          user?.username ?? authProvider.username ?? 'User';

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l10n.t('hi')}, $username!',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Connection duration and last connection time
                          Consumer<VPNProvider>(
                            builder: (context, vpnProvider, child) {
                              if (vpnProvider.isConnected &&
                                  user?.connectionStartTime != null) {
                                // Show current connection duration
                                return Text(
                                  '${l10n.t('connected')}: ${user!.getCurrentConnectionDuration()}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.green.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                );
                              } else if (user?.lastConnectionTime != null) {
                                // Show last connection time
                                final lastConnection =
                                    user!.lastConnectionTime!;
                                final timeAgo = _getTimeAgo(lastConnection);
                                return Text(
                                  '${l10n.t('last_connected')}: $timeAgo',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w400,
                                  ),
                                );
                              } else {
                                return Text(
                                  l10n.t('never_connected'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w400,
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                // Simple connection status
                Consumer<VPNProvider>(
                  builder: (context, vpn, child) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: vpn.isConnected ? Colors.green : Colors.red,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            vpn.isConnected
                                ? Icons.shield
                                : Icons.shield_outlined,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            vpn.isConnected
                                ? l10n.t('protected')
                                : l10n.t('unprotected'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        // Virtual Travel Widget - HIDDEN
        // _buildVirtualTravelWidget(),

        // Simple server count
        Positioned(
          bottom: 100,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_serverMarkers.length}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
          ),
        ),

        // Removed positioned overlay - will use map overlay instead

        // Removed test/welcome card; home now focuses on user data & nav
      ],
    );
  }

  // Get available protocols from servers
  Set<Protocol> _getAvailableProtocols() {
    return _servers
        .map((server) => server.type)
        .where((type) => type != Protocol.unknown)
        .toSet();
  }

  // Filter servers by selected protocol and favorites with caching
  List<Server> _getFilteredServers() {
    final currentQuery = _serverQuery;
    final currentProtocol = _selectedProtocol;
    final currentFavoritesOnly = _showFavoritesOnly;

    // Check if we can use cached result (simplified check)
    if (_lastQuery == currentQuery &&
        _lastProtocol == currentProtocol.toString() && // adapting for cache string check or update cache type later
        _lastFavoritesOnly == currentFavoritesOnly &&
        _cachedResult.isNotEmpty && 
        _cachedResult is List<Server> // Ensure type safety if we didn't update cache type
        ) {
      return _cachedResult; // We need to update _cachedResult type too
    }


    // Update cache
    _lastQuery = currentQuery;
    _lastProtocol = currentProtocol.toString();
    _lastFavoritesOnly = currentFavoritesOnly;
    
    final favoritesProvider = Provider.of<FavoritesProvider>(context, listen: false);

    // Initial filter by protocol
    final List<Server> protocolFiltered = _servers.where((server) {
      if (server.type == Protocol.unknown) return false;
      return server.type == currentProtocol;
    }).toList();

    // Apply favorites filter using provider
    final favoritesFiltered = currentFavoritesOnly
        ? protocolFiltered.where((s) => favoritesProvider.isFavorite(s.id)).toList()
        : protocolFiltered;

    final result = currentQuery.isEmpty
        ? favoritesFiltered
        : favoritesFiltered.where((s) {
            final query = currentQuery.toLowerCase();
            return s.hostname.toLowerCase().contains(query) ||
                   s.country.toLowerCase().contains(query) ||
                   s.city.toLowerCase().contains(query);
          }).toList();
          
    _cachedResult = result;
    return result;
  }

  Widget _buildDynamicServerSelectionSheet(Function modalSetState) {
    // Unused variables removed
    final double screenHeight = MediaQuery.of(context).size.height;
    final double staticHeight =
        screenHeight * 0.95; // Fixed 75% of screen height

    return SizedBox(
      height: staticHeight,
      child: _buildServerSelectionSheet(modalSetState),
    );
  }

  Widget _buildServerSelectionSheet(Function modalSetState) {
    final Set<Protocol> availableProtocols = _getAvailableProtocols();
    // Use _filteredServers directly instead of calculating filtered
    final List<Server> filtered = _filteredServers;
    print('Home Screen: Building server selection sheet with ${filtered.length} servers');

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.blue.shade50],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          // Drag Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header Section
          Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              children: [
                // Title and Close Button
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.purple.shade400,
                            Colors.purple.shade600,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.public,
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
                            l10n.t('server_selector'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.close,
                          color: Colors.grey.shade600,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Combined Info & Protocol Selector
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      // Info Row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                        child: Row(
                          children: [
                            // Server count
                            Text(
                              '${filtered.length}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.t('servers'),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const Spacer(),
                            // Favorite button
                            Consumer<FavoritesProvider>(
                              builder: (context, favoritesProvider, child) {
                                final hasFavorites = favoritesProvider.favorites.isNotEmpty;
                                // Only show if we have favorites? Or always show toggle?
                                // Original logic was: if (_favoriteServers.isNotEmpty)
                                if (hasFavorites) {
                                  return GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _showFavoritesOnly = !_showFavoritesOnly;
                                        _filteredServers = _getFilteredServers();
                                      });
                                      _updateServerMarkers();
                                      modalSetState(() {});
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: _showFavoritesOnly
                                            ? Colors.red.shade500
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Icon(
                                        _showFavoritesOnly
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        color: _showFavoritesOnly
                                            ? Colors.white
                                            : Colors.grey.shade400,
                                        size: 18,
                                      ),
                                    ),
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                          ],
                        ),
                      ),
                      // Protocol Selector
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: availableProtocols.map((protocol) {
                            final isSelected = _selectedProtocol == protocol;
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedProtocol = protocol;
                                  _filteredServers = _getFilteredServers();
                                });
                                // Sync with ProtocolProvider
                                context.read<ProtocolProvider>().setProtocol(protocol);
                                
                                _updateServerMarkers();
                                _saveLastSelectedServerAndProtocol();
                                modalSetState(() {});
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.blue.shade600
                                      : Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.blue.shade600
                                        : Colors.grey.shade200,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  protocol.name.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Server List
          Expanded(
            child: _dataLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(l10n.t('loading_servers')),
                      ],
                    ),
                  )
                : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Colors.red.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error: $_loadError',
                          style: TextStyle(color: Colors.red.shade600),
                        ),
                      ],
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 48,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No servers found',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Try adjusting your search or protocol filter',
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final s = filtered[index];
                      final name = _serverName(s);
                      final location = _serverLocation(s);
                      final host = _serverHost(s);
                      final service = _serverService(s);
                      final usage = _serverUsage(s);
                      final ping = _serverPing(s);
                      final isSelected = _selectedServer == name;
                      // Watch FavoritesProvider for updates in UI
                      final isFavorite = context.watch<FavoritesProvider>().isFavorite(s.id); 

                      // Check if location and ping data is available
                      final hasLocation =
                          location.isNotEmpty && location != 'Unknown';
                      final hasPing =
                          ping.isNotEmpty &&
                          ping != 'N/A' &&
                          ping != 'Unknown' &&
                          ping != 'Unreachable' &&
                          ping != 'Measuring...';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.blue.shade50
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? Colors.blue.shade400
                                : Colors.grey.shade200,
                            width: isSelected ? 1.5 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isSelected
                                  ? Colors.blue.withOpacity(0.1)
                                  : Colors.black.withOpacity(0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              debugPrint('👆 User tapped server: ${s.id} - ${s.hostname}');
                              debugPrint('   Server Config: ${s.config}');
                              
                              setState(() {
                                _selectedServer = name;
                                _selectedServerData = s;
                              });
                              
                              debugPrint('✅ Server selection updated: $_selectedServer (ID: ${_selectedServerData?.id})');
                              
                              _updateServerMarkers(); // Update markers to reflect selection
                              _saveLastSelectedServerAndProtocol(); // Save selection

                              // Move map to selected server location with smooth animation
                              final coordinates = _getLocationCoordinates(
                                _serverLocation(s),
                                s,
                              );
                              if (coordinates != null) {
                                _safeMapMove(coordinates, 3.0);
                                // Add a small delay to ensure smooth transition
                                Future.delayed(
                                  const Duration(milliseconds: 100),
                                  () {
                                    if (mounted) {
                                      _safeMapMove(coordinates, 3.0);
                                    }
                                  },
                                );
                              }

                              Navigator.pop(context);
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  // Server Icon/Flag
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.blue.shade100
                                          : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: _serverFlagUrl(s) != null
                                          ? Image.network(
                                              _serverFlagUrl(s)!,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (context, error, stackTrace) {
                                                    return Icon(
                                                      _getProtocolIcon(service),
                                                      color: isSelected
                                                          ? Colors.blue.shade700
                                                          : Colors
                                                                .grey
                                                                .shade600,
                                                      size: 24,
                                                    );
                                                  },
                                            )
                                          : Icon(
                                              _getProtocolIcon(service),
                                              color: isSelected
                                                  ? Colors.blue.shade700
                                                  : Colors.grey.shade600,
                                              size: 24,
                                            ),
                                    ),
                                  ),

                                  const SizedBox(width: 12),

                                  // Server Info
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Server name with badges
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                name,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                  color: isSelected
                                                      ? Colors.blue.shade900
                                                      : Colors.black87,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            if (isSelected)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.green.shade500,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  l10n.t('active'),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                            const SizedBox(width: 4),
                                            GestureDetector(
                                              onTap: () {
                                                _toggleFavorite(s);
                                                modalSetState(() {});
                                              },
                                              child: Icon(
                                                isFavorite
                                                    ? Icons.favorite
                                                    : Icons.favorite_border,
                                                color: isFavorite
                                                    ? Colors.red.shade500
                                                    : Colors.grey.shade400,
                                                size: 18,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),

                                        // Location and ping info
                                        Row(
                                          children: [
                                            if (hasLocation)
                                              Expanded(
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .location_on_outlined,
                                                      size: 14,
                                                      color:
                                                          Colors.grey.shade500,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Expanded(
                                                      child: Text(
                                                        location,
                                                        style: TextStyle(
                                                          color: Colors
                                                              .grey
                                                              .shade600,
                                                          fontSize: 13,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            if (hasLocation && hasPing)
                                              Container(
                                                width: 3,
                                                height: 3,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade400,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            if (hasPing)
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.speed,
                                                    size: 14,
                                                    color:
                                                        Colors.green.shade600,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    ping,
                                                    style: TextStyle(
                                                      color:
                                                          Colors.green.shade700,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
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
                    },
                  ),
          ),

          // Bottom Padding
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    IconData icon,
    String value,
    String label,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  /// Check if a server is an OpenVPN server
  bool _isOpenVPNServer(Server server) {
    return server.type == Protocol.openvpn;
  }

  /// Download OpenVPN config for a server
  Future<void> _downloadOpenVPNConfig(Server server) async {
    // Show not supported dialog for now as Server model doesn't have config URL
     if (mounted) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(
           content: Text('OpenVPN config download not supported yet for this server type.'),
           backgroundColor: Colors.orange,
         ),
       );
     }
  }

  Widget _buildUsageBadge(String usage) {
    Color color;
    IconData icon;
    switch (usage.toLowerCase()) {
      case 'low':
        color = Colors.green;
        icon = Icons.speed;
        break;
      case 'medium':
        color = Colors.orange;
        icon = Icons.speed;
        break;
      case 'high':
        color = Colors.red;
        icon = Icons.speed;
        break;
      default:
        color = Colors.grey;
        icon = Icons.speed;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.1), color.withOpacity(0.2)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 4),
          Text(
            usage.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getProtocolIcon(Object protocol) {
    String pName = '';
    if (protocol is Protocol) {
      pName = protocol.toString(); // "openvpn"
    } else {
      pName = protocol.toString().toLowerCase();
    }

    switch (pName) {
      case 'openvpn':
        return Icons.vpn_key;
      case 'cisco':
        return Icons.security;
      case 'ikev2':
      case 'ike':
        return Icons.lock;
      case 'wireguard':
        return Icons.wifi_tethering;
      case 'l2tp':
        return Icons.router;
      case 'pptp':
        return Icons.swap_horiz;
      case 'v2ray':
        return Icons.router_outlined;
      default:
        return Icons.public;
    }
  }

  // --- Helpers to map CloudIOS server objects ---
  String _serverName(Server s) {
    return s.hostname;
  }

  String _serverHost(Server s) {
    return s.hostname; // Using hostname as host
  }

  String _serverLocation(Server s) {
    if (s.city.isEmpty) return s.country;
    return '${s.city}, ${s.country}';
  }

  // Extract country from server location string
  String _extractCountryFromLocation(String location) {
    if (location.isEmpty) return 'Unknown';

    final locationLower = location.toLowerCase().trim();

    // Country mapping based on common location patterns
    final countryPatterns = {
      // North America
      'united states': 'United States',
      'united-states': 'United States',
      'usa': 'United States',
      'us': 'United States',
      'america': 'United States',
      'new york': 'United States',
      'los angeles': 'United States',
      'chicago': 'United States',
      'miami': 'United States',
      'dallas': 'United States',
      'seattle': 'United States',
      'san francisco': 'United States',
      'washington': 'United States',
      'boston': 'United States',
      'atlanta': 'United States',
      'denver': 'United States',
      'phoenix': 'United States',
      'las vegas': 'United States',
      'canada': 'Canada',
      'toronto': 'Canada',
      'vancouver': 'Canada',
      'montreal': 'Canada',
      'calgary': 'Canada',

      // Europe
      'united kingdom': 'United Kingdom',
      'uk': 'United Kingdom',
      'england': 'United Kingdom',
      'london': 'United Kingdom',
      'manchester': 'United Kingdom',
      'birmingham': 'United Kingdom',
      'germany': 'Germany',
      'berlin': 'Germany',
      'frankfurt': 'Germany',
      'munich': 'Germany',
      'hamburg': 'Germany',
      'cologne': 'Germany',
      'france': 'France',
      'paris': 'France',
      'marseille': 'France',
      'lyon': 'France',
      'toulouse': 'France',
      'netherlands': 'Netherlands',
      'amsterdam': 'Netherlands',
      'rotterdam': 'Netherlands',
      'the hague': 'Netherlands',
      'sweden': 'Sweden',
      'stockholm': 'Sweden',
      'gothenburg': 'Sweden',
      'malmö': 'Sweden',
      'italy': 'Italy',
      'rome': 'Italy',
      'milan': 'Italy',
      'naples': 'Italy',
      'turin': 'Italy',
      'spain': 'Spain',
      'madrid': 'Spain',
      'barcelona': 'Spain',
      'valencia': 'Spain',
      'seville': 'Spain',
      'switzerland': 'Switzerland',
      'zurich': 'Switzerland',
      'geneva': 'Switzerland',
      'basel': 'Switzerland',
      'austria': 'Austria',
      'vienna': 'Austria',
      'salzburg': 'Austria',
      'poland': 'Poland',
      'warsaw': 'Poland',
      'krakow': 'Poland',
      'gdansk': 'Poland',
      'czech republic': 'Czech Republic',
      'prague': 'Czech Republic',
      'brno': 'Czech Republic',
      'norway': 'Norway',
      'oslo': 'Norway',
      'bergen': 'Norway',
      'denmark': 'Denmark',
      'copenhagen': 'Denmark',
      'aarhus': 'Denmark',
      'finland': 'Finland',
      'helsinki': 'Finland',
      'tampere': 'Finland',
      'belgium': 'Belgium',
      'brussels': 'Belgium',
      'antwerp': 'Belgium',
      'portugal': 'Portugal',
      'lisbon': 'Portugal',
      'porto': 'Portugal',
      'ireland': 'Ireland',
      'dublin': 'Ireland',
      'cork': 'Ireland',
      'bulgaria': 'Bulgaria',
      'sofia': 'Bulgaria',
      'romania': 'Romania',
      'bucharest': 'Romania',
      'hungary': 'Hungary',
      'budapest': 'Hungary',
      'slovakia': 'Slovakia',
      'bratislava': 'Slovakia',
      'slovenia': 'Slovenia',
      'ljubljana': 'Slovenia',
      'croatia': 'Croatia',
      'zagreb': 'Croatia',
      'serbia': 'Serbia',
      'belgrade': 'Serbia',
      'bosnia': 'Bosnia and Herzegovina',
      'sarajevo': 'Bosnia and Herzegovina',
      'montenegro': 'Montenegro',
      'podgorica': 'Montenegro',
      'albania': 'Albania',
      'tirana': 'Albania',
      'north macedonia': 'North Macedonia',
      'macedonia': 'North Macedonia',
      'skopje': 'North Macedonia',
      'greece': 'Greece',
      'athens': 'Greece',
      'cyprus': 'Cyprus',
      'nicosia': 'Cyprus',
      'malta': 'Malta',
      'valletta': 'Malta',
      'latvia': 'Latvia',
      'riga': 'Latvia',
      'lithuania': 'Lithuania',
      'vilnius': 'Lithuania',
      'estonia': 'Estonia',
      'tallinn': 'Estonia',

      // Asia
      'japan': 'Japan',
      'tokyo': 'Japan',
      'osaka': 'Japan',
      'kyoto': 'Japan',
      'yokohama': 'Japan',
      'singapore': 'Singapore',
      'china': 'China',
      'beijing': 'China',
      'shanghai': 'China',
      'guangzhou': 'China',
      'shenzhen': 'China',
      'hong kong': 'Hong Kong',
      'taiwan': 'Taiwan',
      'taipei': 'Taiwan',
      'kaohsiung': 'Taiwan',
      'india': 'India',
      'mumbai': 'India',
      'delhi': 'India',
      'bangalore': 'India',
      'chennai': 'India',
      'kolkata': 'India',
      'south korea': 'South Korea',
      'seoul': 'South Korea',
      'busan': 'South Korea',
      'thailand': 'Thailand',
      'bangkok': 'Thailand',
      'chiang mai': 'Thailand',
      'malaysia': 'Malaysia',
      'kuala lumpur': 'Malaysia',
      'penang': 'Malaysia',
      'indonesia': 'Indonesia',
      'jakarta': 'Indonesia',
      'surabaya': 'Indonesia',
      'philippines': 'Philippines',
      'manila': 'Philippines',
      'cebu': 'Philippines',
      'vietnam': 'Vietnam',
      'ho chi minh': 'Vietnam',
      'hanoi': 'Vietnam',

      // Middle East
      'israel': 'Israel',
      'tel aviv': 'Israel',
      'jerusalem': 'Israel',
      'turkey': 'Turkey',
      'istanbul': 'Turkey',
      'ankara': 'Turkey',
      'uae': 'UAE',
      'dubai': 'UAE',
      'abu dhabi': 'UAE',
      'saudi arabia': 'Saudi Arabia',
      'riyadh': 'Saudi Arabia',
      'jeddah': 'Saudi Arabia',

      // Australia & Oceania
      'australia': 'Australia',
      'sydney': 'Australia',
      'melbourne': 'Australia',
      'perth': 'Australia',
      'brisbane': 'Australia',
      'adelaide': 'Australia',
      'new zealand': 'New Zealand',
      'auckland': 'New Zealand',
      'wellington': 'New Zealand',

      // South America
      'brazil': 'Brazil',
      'sao paulo': 'Brazil',
      'rio de janeiro': 'Brazil',
      'brasilia': 'Brazil',
      'argentina': 'Argentina',
      'buenos aires': 'Argentina',
      'cordoba': 'Argentina',
      'chile': 'Chile',
      'santiago': 'Chile',
      'valparaiso': 'Chile',

      // Africa
      'south africa': 'South Africa',
      'cape town': 'South Africa',
      'johannesburg': 'South Africa',
      'durban': 'South Africa',
      'egypt': 'Egypt',
      'cairo': 'Egypt',
      'alexandria': 'Egypt',
      'nigeria': 'Nigeria',
      'lagos': 'Nigeria',
      'abuja': 'Nigeria',

      // Eastern Europe & Russia
      'russia': 'Russia',
      'moscow': 'Russia',
      'st petersburg': 'Russia',
      'novosibirsk': 'Russia',
      'ukraine': 'Ukraine',
      'kiev': 'Ukraine',
      'kharkiv': 'Ukraine',
    };

    // Check for exact matches first
    if (countryPatterns.containsKey(locationLower)) {
      return countryPatterns[locationLower]!;
    }

    // Check for partial matches (city contains country name)
    for (final entry in countryPatterns.entries) {
      if (locationLower.contains(entry.key) ||
          entry.key.contains(locationLower)) {
        return entry.value;
      }
    }

    // If no match found, return the original location as country
    return location;
  }

  String _serverService(Server s) {
    return s.type.toString();
  }

  String _serverUsage(Server s) {
    // Map rate or random/default
    if (s.rate != null) {
      if (s.rate! < 3) return 'Low';
      if (s.rate! < 7) return 'Medium';
      return 'High';
    }
    return 'Medium';
  }

  String _serverPing(Server s) {
    final serverId = s.id;

    // First priority: Use real measured ping data
    if (_pingResults.containsKey(serverId)) {
      final pingResult = _pingResults[serverId]!;
      if (pingResult.isSuccess) {
        return '${pingResult.latency}ms';
      } else {
        return pingResult.statusText;
      }
    }

    if (s.latency > 0) {
      return '${s.latency}ms';
    }

    // Show "Measuring..." if ping is in progress
    if (_isPingingServers) {
      return 'Measuring...';
    }

    return 'N/A';
  }

  // Save last selected server and protocol
  Future<void> _saveLastSelectedServerAndProtocol() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Save selected server data
      if (_selectedServerData != null) {
        final serverJson = jsonEncode(_selectedServerData!.toJson());
        await prefs.setString('last_selected_server', serverJson);
      }

      // Save selected protocol
      await prefs.setString('last_selected_protocol', _selectedProtocol.toString());

      // Save selected server name for display
      await prefs.setString('last_selected_server_name', _selectedServer);
    } catch (e) {
      // Error saving last selected server/protocol
    }
  }

  // Load last selected server and protocol
  Future<void> _loadLastSelectedServerAndProtocol() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Load selected protocol
      final savedProtocol = prefs.getString('last_selected_protocol');
      if (savedProtocol != null && savedProtocol.isNotEmpty) {
        setState(() {
          _selectedProtocol = Protocol.fromString(savedProtocol);
        });
      }

      // Load selected server name
      final savedServerName = prefs.getString('last_selected_server_name');
      if (savedServerName != null && savedServerName.isNotEmpty) {
        setState(() {
          _selectedServer = savedServerName;
        });
      }

      // Load selected server data
      final savedServerJson = prefs.getString('last_selected_server');
      if (savedServerJson != null && savedServerJson.isNotEmpty) {
        try {
          final serverMap = jsonDecode(savedServerJson) as Map<String, dynamic>;
          final serverData = Server.fromJson(serverMap);
          setState(() {
            _selectedServerData = serverData;
          });

          // Update server markers to reflect the selection
          _updateServerMarkers();
        } catch (e) {
          // Clear invalid data
          await prefs.remove('last_selected_server');
        }
      }

      // If no previous selection exists, select best default server for first-time users
      if (_selectedServerData == null && _servers.isNotEmpty) {
        await _selectBestDefaultServer();
      }
    } catch (e) {
      // Error loading last selected server/protocol
    }
  }

  // Update selected server and protocol
  void _updateSelectedServerAndProtocol(
    Server serverData,
    String serverName,
  ) {
    print('Home Screen: Updated selected server to ${serverData.hostname} (Protocol: ${serverData.type})');
    setState(() {
      _selectedServer = serverName;
      _selectedServerData = serverData;
      // Update protocol based on server's actual protocol
      _selectedProtocol = serverData.type;
    });
    // Sync with ProtocolProvider
    context.read<ProtocolProvider>().setProtocol(serverData.type);
    
    _updateServerMarkers();
    _saveLastSelectedServerAndProtocol();
  }

  // Clear saved server and protocol selection
  Future<void> _clearLastSelectedServerAndProtocol() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_selected_server');
      await prefs.remove('last_selected_protocol');
      await prefs.remove('last_selected_server_name');
    } catch (e) {
      // Error clearing saved server/protocol
    }
  }

  // Select best default server for first-time users
  Future<void> _selectBestDefaultServer() async {
    try {
      // Filter servers: free servers only (or low usage)
      final freeServers = _servers.where((server) {
        final usage = _serverUsage(server).toLowerCase();
        final isFree =
            usage.contains('free') ||
            usage.contains('low') ||
            usage == 'unknown' ||
            usage.isEmpty;
        return isFree;
      }).toList();

      if (freeServers.isEmpty) {
        // If no free servers, fall back to all servers
        freeServers.addAll(_servers);
      }

      // Sort by ping (lowest first) and usage (lowest first)
      freeServers.sort((a, b) {
        // Get ping values - prioritize real ping results
        final aServerId = a.id;
        final bServerId = b.id;

        double aPing = 999.0;
        double bPing = 999.0;

        // Use real ping results if available
        if (_pingResults.containsKey(aServerId)) {
          final pingResult = _pingResults[aServerId]!;
          if (pingResult.isSuccess) {
            aPing = pingResult.latency.toDouble();
          }
        } else {
          // Fall back to API ping data (latency field)
          aPing = a.latency.toDouble();
          if (aPing == 0) aPing = _extractPingValue(_serverPing(a));
        }

        if (_pingResults.containsKey(bServerId)) {
          final pingResult = _pingResults[bServerId]!;
          if (pingResult.isSuccess) {
            bPing = pingResult.latency.toDouble();
          }
        } else {
           // Fall back
          bPing = b.latency.toDouble();
          if (bPing == 0) bPing = _extractPingValue(_serverPing(b));
        }

        // Primary sort: by ping (lower is better)
        final pingComparison = aPing.compareTo(bPing);
        if (pingComparison != 0) return pingComparison;

        // Secondary sort: by usage (lower is better)
        final aUsage = _getUsageScore(_serverUsage(a));
        final bUsage = _getUsageScore(_serverUsage(b));
        return aUsage.compareTo(bUsage);
      });

      // Select the best server (first in sorted list)
      if (freeServers.isNotEmpty) {
        final bestServer = freeServers.first;
        final bestServerName = _serverName(bestServer);

        // Update selected server
        // Assuming _updateSelectedServerAndProtocol handles Server now? 
        // Or wait, need to check that too!
        _updateSelectedServerAndProtocol(bestServer, bestServerName);

        // Update UI
        _updateServerMarkers();

        // Show notification to user
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Auto-selected best server: $bestServerName',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.green.shade600,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Error selecting default server - continue without selection
    }
  }

  // Extract numeric ping value from ping string
  double _extractPingValue(String pingStr) {
    if (pingStr == 'N/A' || pingStr.isEmpty || pingStr == 'Measuring...') {
      return 999.0; // High value for unknown/measuring pings
    }

    // Extract numeric value from string like "45ms" or "120"
    final numericStr = pingStr.replaceAll(RegExp(r'[^\d.]'), '');
    return double.tryParse(numericStr) ?? 999.0;
  }

  // Get usage score (lower is better)
  int _getUsageScore(String usage) {
    final usageLower = usage.toLowerCase();

    if (usageLower.contains('free')) return 0;
    if (usageLower.contains('low')) return 1;
    if (usageLower.contains('medium')) return 2;
    if (usageLower.contains('high')) return 3;
    if (usageLower.contains('full')) return 4;

    // Unknown usage gets medium priority
    return 2;
  }

  // Start pinging all servers to get real latency data
  Future<void> _startPingingServers() async {
    if (_servers.isEmpty || _isPingingServers) return;

    setState(() {
      _isPingingServers = true;
    });

    try {
      // First, try to get cached results from background service
      int cachedCount = 0;
      final serversNeedingPing = <Server>[];
      final pingService = PingService(); // Assuming instance or singleton access

      for (final server in _servers) {
        final host = _serverHost(server);
        if (host.isNotEmpty) {
          final cached = pingService.getCachedPing(host, maxAgeMinutes: 2);
          if (cached != null) {
            // Use cached result
            _pingResults[server.id] = cached;
            cachedCount++;
          } else {
            // Need to ping this server
            serversNeedingPing.add(server);
          }
        }
      }

      // Update UI with cached results
      if (cachedCount > 0) {
        _updateServerMarkers();
      }

      // If we have cached results for most servers, we're done
      if (serversNeedingPing.length <= _servers.length * 0.2) {
        // Less than 20% need pinging
        setState(() {
          _isPingingServers = false;
        });
        return;
      }

      // Ping remaining servers in batches
      final batchSize = 3; // Smaller batches
      final batches = <List<Server>>[];

      for (int i = 0; i < serversNeedingPing.length; i += batchSize) {
        final end = (i + batchSize < serversNeedingPing.length)
            ? i + batchSize
            : serversNeedingPing.length;
        batches.add(serversNeedingPing.sublist(i, end));
      }

      // Process batches sequentially
      for (int batchIndex = 0; batchIndex < batches.length; batchIndex++) {
        final batch = batches[batchIndex];

        // Ping servers in current batch concurrently
        final futures = batch.map((server) async {
          final serverId = server.id;
          final host = _serverHost(server);

          if (host.isNotEmpty && serverId.isNotEmpty) {
             // Port is not in Server model, assume 80 or 443. 
             // Or maybe we can skip port? PingService uses string host.
             // Usually ICMP ping or TCP ping on port. 
             // Default to 443.
             try {
                final result = await pingService.pingServer(
                  host,
                  port: 443, 
                  timeout: 3000,
                );

                if (mounted) {
                   setState(() {
                     _pingResults[serverId] = result;
                   });
                }
             } catch (e) {
               // Ping failed
             }
          }
        });

        await Future.wait(futures);

        // Small delay between batches
        if (batchIndex < batches.length - 1) {
          await Future.delayed(const Duration(milliseconds: 500));
        }

        // Update UI after each batch
        if (mounted) {
           _updateServerMarkers();
        }
      }
    } catch (e) {
      // Error during server pinging
    } finally {
      if (mounted) {
        setState(() {
          _isPingingServers = false;
        });
      }
    }
  }

  // Removed _serverFlagUrl as it is now redundant or dealt with elsewhere

  /// Toggle favorite status for a server using FavoritesProvider
  Future<void> _toggleFavorite(Server server) async {
    final favoritesProvider = context.read<FavoritesProvider>();
    if (favoritesProvider.isFavorite(server.id)) {
      await favoritesProvider.removeFavorite(server);
    } else {
      await favoritesProvider.addFavorite(server);
    }
  }

  /// Check if a server is a favorite using FavoritesProvider
  bool _isFavorite(Server server) {
    return context.read<FavoritesProvider>().isFavorite(server.id);
  }

  // Background coordinate computation
  Future<LatLng?> _computeLocationCoordinatesInBackground(
    String location,
    Server? serverData,
  ) async {
    return await compute(_computeCoordinatesIsolate, {
      'location': location,
      'serverData': serverData?.toJson(),
    });
  }

  // Convert location name to coordinates with caching - using country-based grouping
  LatLng? _getLocationCoordinates(
    String location, [
    Server? serverData,
  ]) {
    if (location.isEmpty) return null;

    // Extract country from location for proper grouping
    final country = _extractCountryFromLocation(location);

    // Use country for caching instead of individual server locations
    final cacheKey = country;
    if (_coordinateCache.containsKey(cacheKey)) {
      final cached = _coordinateCache[cacheKey];
      return cached;
    }

    // Check if computation is already in progress
    if (_coordinateComputations.containsKey(cacheKey)) {
      return null; // Return null for now, will be available after computation
    }

    // Start background computation
    _coordinateComputations[cacheKey] = _computeLocationCoordinatesInBackground(
      location,
      serverData,
    );

    // Handle the result asynchronously
    _coordinateComputations[cacheKey]!
        .then((result) {
          if (result != null && mounted) {
            _coordinateCache[cacheKey] = result;
            _coordinateComputations.remove(cacheKey);

            // Update UI with new coordinates
            setState(() {
              _updateServerMarkers();
            });
          } else {
            _coordinateComputations.remove(cacheKey);
          }
        })
        .catchError((error) {
          _coordinateComputations.remove(cacheKey);
        });

    // Return null for now - coordinates will be available after background computation
    return null;
  }

  // Get coordinates for known locations
  LatLng? _getKnownLocationCoordinates(String location) {
    final locationLower = location.toLowerCase().trim();

    // Major cities and countries with accurate coordinates
    final knownLocations = {
      // North America
      'united states': LatLng(39.8283, -98.5795),
      'united-states': LatLng(39.8283, -98.5795),
      'us': LatLng(39.8283, -98.5795),
      'usa': LatLng(39.8283, -98.5795),
      'america': LatLng(39.8283, -98.5795),
      'canada': LatLng(56.1304, -106.3468),
      'new york': LatLng(40.7128, -74.0060),
      'los angeles': LatLng(34.0522, -118.2437),
      'chicago': LatLng(41.8781, -87.6298),
      'miami': LatLng(25.7617, -80.1918),
      'dallas': LatLng(32.7767, -96.7970),
      'seattle': LatLng(47.6062, -122.3321),
      'toronto': LatLng(43.6532, -79.3832),
      'vancouver': LatLng(49.2827, -123.1207),

      // Europe
      'united kingdom': LatLng(55.3781, -3.4360),
      'uk': LatLng(55.3781, -3.4360),
      'england': LatLng(52.3555, -1.1743),
      'london': LatLng(51.5074, -0.1278),
      'germany': LatLng(51.1657, 10.4515),
      'berlin': LatLng(52.5200, 13.4050),
      'frankfurt': LatLng(50.1109, 8.6821),
      'munich': LatLng(48.1351, 11.5820),
      'france': LatLng(46.2276, 2.2137),
      'paris': LatLng(48.8566, 2.3522),
      'netherlands': LatLng(52.1326, 5.2913),
      'amsterdam': LatLng(52.3676, 4.9041),
      'sweden': LatLng(60.1282, 18.6435),
      'stockholm': LatLng(59.3293, 18.0686),
      'italy': LatLng(41.8719, 12.5674),
      'rome': LatLng(41.9028, 12.4964),
      'milan': LatLng(45.4642, 9.1900),
      'spain': LatLng(40.4637, -3.7492),
      'madrid': LatLng(40.4168, -3.7038),
      'barcelona': LatLng(41.3851, 2.1734),
      'switzerland': LatLng(46.8182, 8.2275),
      'zurich': LatLng(47.3769, 8.5417),
      'austria': LatLng(47.5162, 14.5501),
      'vienna': LatLng(48.2082, 16.3738),
      'poland': LatLng(51.9194, 19.1451),
      'warsaw': LatLng(52.2297, 21.0122),
      'czech republic': LatLng(49.8175, 15.4730),
      'prague': LatLng(50.0755, 14.4378),
      'norway': LatLng(60.4720, 8.4689),
      'oslo': LatLng(59.9139, 10.7522),
      'denmark': LatLng(56.2639, 9.5018),
      'copenhagen': LatLng(55.6761, 12.5683),
      'finland': LatLng(61.9241, 25.7482),
      'helsinki': LatLng(60.1699, 24.9384),
      'belgium': LatLng(50.5039, 4.4699),
      'brussels': LatLng(50.8503, 4.3517),
      'portugal': LatLng(39.3999, -8.2245),
      'lisbon': LatLng(38.7223, -9.1393),
      'ireland': LatLng(53.1424, -7.6921),
      'dublin': LatLng(53.3498, -6.2603),
      'bulgaria': LatLng(42.7339, 25.4858),
      'sofia': LatLng(42.6977, 23.3219),
      'romania': LatLng(45.9432, 24.9668),
      'bucharest': LatLng(44.4268, 26.1025),
      'hungary': LatLng(47.1625, 19.5033),
      'budapest': LatLng(47.4979, 19.0402),
      'slovakia': LatLng(48.6690, 19.6990),
      'bratislava': LatLng(48.1486, 17.1077),
      'slovenia': LatLng(46.1512, 14.9955),
      'ljubljana': LatLng(46.0569, 14.5058),
      'croatia': LatLng(45.1000, 15.2000),
      'zagreb': LatLng(45.8150, 15.9819),
      'serbia': LatLng(44.0165, 21.0059),
      'belgrade': LatLng(44.7866, 20.4489),
      'bosnia': LatLng(43.9159, 17.6791),
      'sarajevo': LatLng(43.8563, 18.4131),
      'montenegro': LatLng(42.7087, 19.3744),
      'podgorica': LatLng(42.4304, 19.2594),
      'albania': LatLng(41.1533, 20.1683),
      'tirana': LatLng(41.3275, 19.8187),
      'north macedonia': LatLng(41.6086, 21.7453),
      'skopje': LatLng(41.9973, 21.4280),
      'greece': LatLng(39.0742, 21.8243),
      'athens': LatLng(37.9838, 23.7275),
      'cyprus': LatLng(35.1264, 33.4299),
      'nicosia': LatLng(35.1856, 33.3823),
      'malta': LatLng(35.9375, 14.3754),
      'valletta': LatLng(35.8989, 14.5146),
      'latvia': LatLng(56.8796, 24.6032),
      'riga': LatLng(56.9496, 24.1052),
      'lithuania': LatLng(55.1694, 23.8813),
      'vilnius': LatLng(54.6872, 25.2797),
      'estonia': LatLng(58.5953, 25.0136),
      'tallinn': LatLng(59.4370, 24.7536),

      // Asia
      'japan': LatLng(36.2048, 138.2529),
      'tokyo': LatLng(35.6762, 139.6503),
      'osaka': LatLng(34.6937, 135.5023),
      'singapore': LatLng(1.3521, 103.8198),
      'china': LatLng(35.8617, 104.1954),
      'beijing': LatLng(39.9042, 116.4074),
      'shanghai': LatLng(31.2304, 121.4737),
      'hong kong': LatLng(22.3193, 114.1694),
      'taiwan': LatLng(23.6978, 120.9605),
      'taipei': LatLng(25.0330, 121.5654),
      'india': LatLng(20.5937, 78.9629),
      'mumbai': LatLng(19.0760, 72.8777),
      'delhi': LatLng(28.7041, 77.1025),
      'bangalore': LatLng(12.9716, 77.5946),
      'south korea': LatLng(35.9078, 127.7669),
      'seoul': LatLng(37.5665, 126.9780),
      'thailand': LatLng(15.8700, 100.9925),
      'bangkok': LatLng(13.7563, 100.5018),
      'malaysia': LatLng(4.2105, 101.9758),
      'kuala lumpur': LatLng(3.1390, 101.6869),
      'indonesia': LatLng(-0.7893, 113.9213),
      'jakarta': LatLng(-6.2088, 106.8456),
      'philippines': LatLng(12.8797, 121.7740),
      'manila': LatLng(14.5995, 120.9842),
      'vietnam': LatLng(14.0583, 108.2772),
      'ho chi minh': LatLng(10.8231, 106.6297),

      // Middle East
      'israel': LatLng(31.0461, 34.8516),
      'tel aviv': LatLng(32.0853, 34.7818),
      'turkey': LatLng(38.9637, 35.2433),
      'istanbul': LatLng(41.0082, 28.9784),
      'uae': LatLng(23.4241, 53.8478),
      'dubai': LatLng(25.2048, 55.2708),
      'saudi arabia': LatLng(23.8859, 45.0792),

      // Australia & Oceania
      'australia': LatLng(-25.2744, 133.7751),
      'sydney': LatLng(-33.8688, 151.2093),
      'melbourne': LatLng(-37.8136, 144.9631),
      'perth': LatLng(-31.9505, 115.8605),
      'brisbane': LatLng(-27.4698, 153.0251),
      'new zealand': LatLng(-40.9006, 174.8860),
      'auckland': LatLng(-36.8485, 174.7633),

      // South America
      'brazil': LatLng(-14.2350, -51.9253),
      'sao paulo': LatLng(-23.5558, -46.6396),
      'rio de janeiro': LatLng(-22.9068, -43.1729),
      'argentina': LatLng(-38.4161, -63.6167),
      'buenos aires': LatLng(-34.6118, -58.3960),
      'chile': LatLng(-35.6751, -71.5430),
      'santiago': LatLng(-33.4489, -70.6693),

      // Africa
      'south africa': LatLng(-30.5595, 22.9375),
      'cape town': LatLng(-33.9249, 18.4241),
      'johannesburg': LatLng(-26.2041, 28.0473),
      'egypt': LatLng(26.0975, 31.2357),
      'cairo': LatLng(30.0444, 31.2357),
      'nigeria': LatLng(9.0820, 8.6753),
      'lagos': LatLng(6.5244, 3.3792),

      // Eastern Europe & Russia
      'russia': LatLng(61.5240, 105.3188),
      'moscow': LatLng(55.7558, 37.6176),
      'st petersburg': LatLng(59.9311, 30.3609),
      'ukraine': LatLng(48.3794, 31.1656),
      'kiev': LatLng(50.4501, 30.5234),
      'belarus': LatLng(53.7098, 27.9534),
      'minsk': LatLng(53.9006, 27.5590),
      'moldova': LatLng(47.4116, 28.3699),
      'chisinau': LatLng(47.0105, 28.8638),

      // More Middle East
      'iran': LatLng(32.4279, 53.6880),
      'tehran': LatLng(35.6892, 51.3890),
      'iraq': LatLng(33.2232, 43.6793),
      'baghdad': LatLng(33.3152, 44.3661),
      'jordan': LatLng(30.5852, 36.2384),
      'amman': LatLng(31.9454, 35.9284),
      'lebanon': LatLng(33.8547, 35.8623),
      'beirut': LatLng(33.8938, 35.5018),
      'syria': LatLng(34.8021, 38.9968),
      'damascus': LatLng(33.5138, 36.2765),
      'kuwait': LatLng(29.3117, 47.4818),
      'kuwait city': LatLng(29.3759, 47.9774),
      'qatar': LatLng(25.3548, 51.1839),
      'doha': LatLng(25.2760, 51.5200),
      'bahrain': LatLng(25.9304, 50.6378),
      'manama': LatLng(26.2285, 50.5860),
      'oman': LatLng(21.4735, 55.9754),
      'muscat': LatLng(23.5859, 58.4059),
      'yemen': LatLng(15.5527, 48.5164),
      'sanaa': LatLng(15.3694, 44.1910),

      // More Africa
      'morocco': LatLng(31.7917, -7.0926),
      'rabat': LatLng(34.0209, -6.8416),
      'casablanca': LatLng(33.5731, -7.5898),
      'algeria': LatLng(28.0339, 1.6596),
      'algiers': LatLng(36.7538, 3.0588),
      'tunisia': LatLng(33.8869, 9.5375),
      'tunis': LatLng(36.8065, 10.1815),
      'libya': LatLng(26.3351, 17.2283),
      'tripoli': LatLng(32.8872, 13.1913),
      'sudan': LatLng(12.8628, 30.2176),
      'khartoum': LatLng(15.5007, 32.5599),
      'ethiopia': LatLng(9.1450, 40.4897),
      'addis ababa': LatLng(9.0320, 38.7469),
      'kenya': LatLng(-0.0236, 37.9062),
      'nairobi': LatLng(-1.2921, 36.8219),
      'tanzania': LatLng(-6.3690, 34.8888),
      'dar es salaam': LatLng(-6.7924, 39.2083),
      'uganda': LatLng(1.3733, 32.2903),
      'kampala': LatLng(0.3476, 32.5825),
      'ghana': LatLng(7.9465, -1.0232),
      'accra': LatLng(5.6037, -0.1870),
      'ivory coast': LatLng(7.5400, -5.5471),
      'abidjan': LatLng(5.3600, -4.0083),
      'senegal': LatLng(14.4974, -14.4524),
      'dakar': LatLng(14.7167, -17.4677),

      // More Asia-Pacific
      'pakistan': LatLng(30.3753, 69.3451),
      'islamabad': LatLng(33.6844, 73.0479),
      'karachi': LatLng(24.8607, 67.0011),
      'bangladesh': LatLng(23.6850, 90.3563),
      'dhaka': LatLng(23.8103, 90.4125),
      'sri lanka': LatLng(7.8731, 80.7718),
      'colombo': LatLng(6.9271, 79.8612),
      'myanmar': LatLng(21.9162, 95.9560),
      'yangon': LatLng(16.8661, 96.1951),
      'cambodia': LatLng(12.5657, 104.9910),
      'phnom penh': LatLng(11.5564, 104.9282),
      'laos': LatLng(19.8563, 102.4955),
      'vientiane': LatLng(17.9757, 102.6331),
      'mongolia': LatLng(46.8625, 103.8467),
      'ulaanbaatar': LatLng(47.8864, 106.9057),
      'nepal': LatLng(28.3949, 84.1240),
      'kathmandu': LatLng(27.7172, 85.3240),
      'bhutan': LatLng(27.5142, 90.4336),
      'thimphu': LatLng(27.4728, 89.6393),
      'maldives': LatLng(3.2028, 73.2207),
      'male': LatLng(4.1755, 73.5093),
    };

    // Check for exact matches first
    if (knownLocations.containsKey(locationLower)) {
      return knownLocations[locationLower];
    }

    // Check for partial matches
    for (final entry in knownLocations.entries) {
      if (locationLower.contains(entry.key) ||
          entry.key.contains(locationLower)) {
        return entry.value;
      }
    }

    return null;
  }

  // Enhanced advanced marker with improved animations and ping visualization
  Widget _buildAdvancedMarker(
    Server server,
    LatLng coordinates,
    bool isSelected,
  ) {
    final serverName = _serverName(server);
    final ping = _serverPing(server);
    final pingValue = int.tryParse(ping.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    final isFavorite = _isFavorite(server);
    final location = _serverLocation(server);

    // Enhanced ping-based styling
    Color pingColor;
    IconData pingIcon;
    if (pingValue <= 50) {
      pingColor = Colors.green;
      pingIcon = Icons.flash_on;
    } else if (pingValue <= 100) {
      pingColor = Colors.orange;
      pingIcon = Icons.speed;
    } else {
      pingColor = Colors.red;
      pingIcon = Icons.warning;
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMarkerServer = server;
          _selectedMarkerPosition = coordinates;
        });
      },
      child: StatefulBuilder(
        builder: (context, setMarkerState) {
          bool isHovered = false;

          return MouseRegion(
            onEnter: (_) => setMarkerState(() => isHovered = true),
            onExit: (_) => setMarkerState(() => isHovered = false),
            child: SizedBox(
              width: 200, // Much larger container for bubbles
              height: 200, // Much larger container for bubbles
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Subtle ripple effect for better visual feedback
                  if (isSelected || isHovered)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: isSelected ? 45 : 38,
                      height: isSelected ? 45 : 38,
                      decoration: BoxDecoration(
                        color: pingColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                    ),

                  // Enhanced main marker
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: isSelected ? 28 : 24,
                    height: isSelected ? 28 : 24,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isSelected
                            ? [Colors.blue.shade400, Colors.blue.shade700]
                            : [pingColor, pingColor.withOpacity(0.8)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withOpacity(0.8),
                        width: isSelected ? 3 : 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isSelected ? Colors.blue : pingColor)
                              .withOpacity(0.6),
                          blurRadius: isSelected ? 10 : 8,
                          spreadRadius: isSelected ? 3 : 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      isSelected ? Icons.location_on : pingIcon,
                      color: Colors.white,
                      size: isSelected ? 16 : 14,
                    ),
                  ),

                  // Enhanced favorite indicator
                  if (isFavorite)
                    Positioned(
                      top: 32,
                      right: 32,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.star,
                          color: Colors.white,
                          size: 8,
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

  // Advanced cluster marker with server count and performance indicators
  Widget _buildClusterMarker(ServerCluster cluster) {
    final averagePing = cluster.getAveragePing(_pingResults);
    final averagePingDisplay = cluster.getAveragePingDisplay(_pingResults);
    final serverCount = cluster.count;

    // Cluster color based on average performance
    Color clusterColor;
    if (averagePing <= 0) {
      clusterColor = Colors.grey; // No ping data available
    } else if (averagePing <= 50) {
      clusterColor = Colors.green;
    } else if (averagePing <= 100) {
      clusterColor = Colors.orange;
    } else {
      clusterColor = Colors.red;
    }

    return GestureDetector(
      onTap: () {
        // Show cluster expansion or server selection dialog
        _showClusterServersDialog(cluster);
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cluster background with pulse animation
          AnimatedContainer(
            duration: const Duration(milliseconds: 800),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: clusterColor.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
          ),
          // Main cluster circle
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [clusterColor, clusterColor.withOpacity(0.8)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: clusterColor.withOpacity(0.6),
                  blurRadius: 12,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: Center(
              child: Text(
                serverCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          // Performance indicator
          Positioned(
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: clusterColor, width: 1),
              ),
              child: Text(
                averagePingDisplay,
                style: TextStyle(
                  color: clusterColor,
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show cluster servers dialog
  void _showClusterServersDialog(ServerCluster cluster) {
    // Get country name from the first server in cluster
    final firstServer = cluster.servers.first;
    final firstLocation = _serverLocation(firstServer);
    final country = _extractCountryFromLocation(firstLocation);
    final averagePingDisplay = cluster.getAveragePingDisplay(_pingResults);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '$country ${l10n.t('servers')} (${cluster.count}) • $averagePingDisplay ${l10n.t('avg')}',
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: cluster.servers.length,
            itemBuilder: (context, index) {
              final server = cluster.servers[index];
              final name = _serverName(server);
              final location = _serverLocation(server);
              final ping = _serverPing(server);

              return ListTile(
                leading: Icon(
                  Icons.location_on,
                  color:
                      (int.tryParse(ping.replaceAll(RegExp(r'[^\d]'), '')) ??
                              0) <=
                          50
                      ? Colors.green
                      : Colors.orange,
                ),
                title: Text(name),
                subtitle: Text('$location • $ping'),
                trailing: IconButton(
                  icon: Icon(
                    _isFavorite(server) ? Icons.star : Icons.star_border,
                  ),
                  onPressed: () => _toggleFavorite(server),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _updateSelectedServerAndProtocol(server, name);

                  // Move map to selected server
                  final coordinates = _getLocationCoordinates(location, server);
                  if (coordinates != null) {
                    _safeMapMove(coordinates, 3.0);
                  }
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.t('close')),
          ),
        ],
      ),
    );
  }

  // Build connection path between user and selected server
  Widget _buildConnectionPath() {
    if (_userLocation == null || _selectedServerData == null) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _selectedLineColorAnimation,
      builder: (context, child) {
        List<Polyline> polylines = [];

        // ONLY draw lines to ALL servers - but color ONLY the selected one with animation
        for (final server in _servers) {
          final serverLocation = _getLocationCoordinates(
            _serverLocation(server),
            server,
          );
          if (serverLocation == null) continue;

          // Check if this is the selected server using unique RasID
          final isSelectedServer =
              server.id ==
              _selectedServerData!.id;

          if (isSelectedServer) {
            // ONLY the selected server gets animated colored line
            final animatedColor =
                _selectedLineColorAnimation.value ?? _targetSelectedLineColor;
            final opacity = animatedColor == Colors.green
                ? 0.8
                : animatedColor == Colors.orange
                ? 0.8
                : 0.6;

            // Add animated colored line for selected server
            polylines.add(
              Polyline(
                points: [_userLocation!, serverLocation],
                strokeWidth: 3.0,
                color: animatedColor.withOpacity(opacity),
                pattern: const StrokePattern.dotted(),
              ),
            );

            // Add animated glow effect
            polylines.add(
              Polyline(
                points: [_userLocation!, serverLocation],
                strokeWidth: 6.0,
                color: animatedColor.withOpacity(opacity * 0.3),
              ),
            );
          } else {
            // ALL other servers get red line - NEVER changes
            polylines.add(
              Polyline(
                points: [_userLocation!, serverLocation],
                strokeWidth: 1.5,
                color: Colors.red.withOpacity(0.3),
                pattern: const StrokePattern.dotted(),
              ),
            );
          }
        }

        return PolylineLayer(polylines: polylines);
      },
    );
  }

  // Simplified server markers update with animations
  void _updateServerMarkers() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () {
      if (!mounted) return;

      final markers = <Marker>[];
      final serversToShow = _getFilteredServers();
      final clusteredServers = _clusterServers(serversToShow);

      for (final cluster in clusteredServers) {
        if (cluster.servers.length == 1) {
          // Single server marker
          final server = cluster.servers.first;
          final isSelected = _selectedServer == _serverName(server);

          markers.add(
            Marker(
              point: cluster.center,
              width: 200, // Match the container size
              height: 200, // Match the container size
              child: _buildAdvancedMarker(server, cluster.center, isSelected),
            ),
          );
        } else {
          // Clustered servers marker
          markers.add(
            Marker(
              point: cluster.center,
              width: 48,
              height: 48,
              child: _buildClusterMarker(cluster),
            ),
          );
        }
      }

      if (mounted) {
        setState(() {
          _serverMarkers = markers;
        });
      }
    });
  }

  // Server clustering implementation - group by country or show individual servers
  List<ServerCluster> _clusterServers(List<Server> servers) {
    final clusters = <ServerCluster>[];

    // For cloudios flavor, show individual servers instead of grouping by country
    if (!EnvironmentConfig.showCountriesFeature) {
      for (final server in servers) {
        final location = _serverLocation(server);
        final coordinates = _getLocationCoordinates(location, server);
        if (coordinates == null) continue;

        final cluster = ServerCluster(
          center: coordinates,
          servers: [server], // Individual server per cluster
        );
        clusters.add(cluster);
      }
      return clusters;
    }

    // Original country-based clustering for other flavors
    final countryGroups = <String, List<Server>>{};

    // Group servers by country
    for (final server in servers) {
      final location = _serverLocation(server);
      final country = _extractCountryFromLocation(location);

      if (!countryGroups.containsKey(country)) {
        countryGroups[country] = [];
      }
      countryGroups[country]!.add(server);
    }

    // Create clusters for each country
    for (final entry in countryGroups.entries) {
      // final country = entry.key; // Unused
      final countryServers = entry.value;
      final country = _extractCountryFromLocation(_serverLocation(countryServers.first));

      final coordinates = _getLocationCoordinates(country);
      if (coordinates == null) continue;

      final cluster = ServerCluster(
        center: coordinates,
        servers: countryServers,
      );
      clusters.add(cluster);
    }

    return clusters;
  }

  // Calculate distance between coordinates (simplified Haversine)
  double _calculateDistance(LatLng point1, LatLng point2) {
    const double earthRadius = 6371;

    final double dLat = (point2.latitude - point1.latitude) * (math.pi / 180);
    final double dLon = (point2.longitude - point1.longitude) * (math.pi / 180);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(point1.latitude * (math.pi / 180)) *
            math.cos(point2.latitude * (math.pi / 180)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  // Map overlay for server info
  Widget _buildMapOverlay(Server server, LatLng position) {
    final vpn = Provider.of<VPNProvider>(context, listen: true);
    final name = _serverName(server);
    final location = _serverLocation(server);
    final service = _serverService(server);
    final ping = _serverPing(server);
    final isSelected = _selectedServer == name;
    // Check if this specific server is the one actually connected
    final isConnectedToThisServer =
        vpn.isConnected &&
        vpn.currentConnection != null &&
        (vpn.currentConnection!.name == name ||
            vpn.currentConnection!.name == _serverName(server));
    final isConnected = isConnectedToThisServer;
    final flagUrl = _serverFlagUrl(server);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Enhanced arrow pointing to marker
        Container(
          width: 0,
          height: 0,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: Colors.transparent, width: 10),
              right: BorderSide(color: Colors.transparent, width: 10),
              top: BorderSide(color: Colors.white, width: 10),
            ),
          ),
        ),
        // Enhanced main overlay content
        Container(
          width: 250,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Colors.grey.shade50],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 8),
                spreadRadius: 2,
              ),
              BoxShadow(
                color: Colors.blue.withOpacity(0.05),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Enhanced header with flag and close button
                Row(
                  children: [
                    // Enhanced flag container
                    Container(
                      width: 48,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Colors.grey.shade300,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(1),
                        child: flagUrl != null
                            ? Image.network(
                                flagUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          _getFlagColor(location),
                                          _getFlagColor(
                                            location,
                                          ).withOpacity(0.8),
                                        ],
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        _getFlagEmoji(location),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  );
                                },
                              )
                            : Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      _getFlagColor(location),
                                      _getFlagColor(location).withOpacity(0.8),
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    _getFlagEmoji(location),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    // Enhanced server info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            location,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Enhanced close button
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedMarkerServer = null;
                          _selectedMarkerPosition = null;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.grey.shade100,
                              Colors.grey.shade200,
                            ],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 2,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Enhanced ping indicator only - aligned to left
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _getPingColor(ping),
                          _getPingColor(ping).withOpacity(0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: _getPingColor(ping).withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.speed, color: Colors.white, size: 12),
                        const SizedBox(width: 3),
                        Text(
                          ping,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Enhanced connect button
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (isConnected
                                    ? Colors.green
                                    : vpn.isConnecting
                                    ? Colors.orange
                                    : Colors.blue)
                                .withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      // Check if this server is the one currently connected/connecting
                      final isThisServerActive =
                          (isConnected) ||
                          (vpn.isConnecting && _selectedServer == name) ||
                          (vpn.isDisconnecting &&
                              vpn.currentConnection?.name == name);

                      if (isThisServerActive) {
                        // Disconnect if this server is connected, connecting, or disconnecting
                        _disconnectFromCurrent();
                      } else {
                        // Connect to the selected server
                        _updateSelectedServerAndProtocol(server, name);

                        // Move map to selected server location with smooth animation
                        final coordinates = _getLocationCoordinates(
                          _serverLocation(server),
                          server,
                        );
                        if (coordinates != null) {
                          _safeMapMove(coordinates, 3.0);
                          // Add a small delay to ensure smooth transition
                          Future.delayed(const Duration(milliseconds: 50), () {
                            if (mounted) {
                              _safeMapMove(coordinates, 3.0);
                            }
                          });
                        }

                        // Close overlay
                        setState(() {
                          _selectedMarkerServer = null;
                          _selectedMarkerPosition = null;
                        });

                        // Connect to the selected server
                        _connectSelected();
                      }
                    },
                    icon: Icon(
                      isConnected
                          ? Icons.power_settings_new
                          : (vpn.isConnecting || vpn.isDisconnecting)
                          ? Icons.stop
                          : Icons.power_settings_new,
                      size: 18,
                    ),
                    label: Text(
                      isConnected
                          ? 'Disconnect'
                          : (vpn.isConnecting && _selectedServer == name)
                          ? 'Stop Connecting'
                          : (vpn.isDisconnecting &&
                                vpn.currentConnection?.name == name)
                          ? 'Disconnecting...'
                          : 'Connect Now',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isConnected
                          ? Colors.green
                          : (vpn.isConnecting && _selectedServer == name)
                          ? Colors.orange
                          : (vpn.isDisconnecting &&
                                vpn.currentConnection?.name == name)
                          ? Colors.red
                          : Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Helper method to extract host from server data
  String _extractHost(Map<String, dynamic> server) {
    // Try different possible host fields
    String host = '';

    if (server['RasDomain'] != null &&
        server['RasDomain'].toString().isNotEmpty) {
      host = server['RasDomain'].toString();
    } else if (server['RasIP'] != null &&
        server['RasIP'].toString().isNotEmpty) {
      host = server['RasIP'].toString();
    } else if (server['ServiceName'] != null) {
      host = server['ServiceName'].toString();
    }

    // Clean up the host (remove protocols, ports, etc.)
    host = host.replaceAll(RegExp(r'^https?://'), '');
    host = host.split(':').first;
    host = host.split('/').first;

    return host;
  }

  // Helper methods for overlay
  String _serverFlagUrl(Server server) {
    return 'https://flagcdn.com/w40/${server.countryCode.toLowerCase()}.png';
  }

  Color _getFlagColor(String location) {
    // Simple color mapping based on location
    final locationLower = location.toLowerCase();
    if (locationLower.contains('us') ||
        locationLower.contains('united states')) {
      return Colors.blue;
    } else if (locationLower.contains('uk') ||
        locationLower.contains('united kingdom')) {
      return Colors.red;
    } else if (locationLower.contains('germany') ||
        locationLower.contains('de')) {
      return Colors.amber;
    } else if (locationLower.contains('france') ||
        locationLower.contains('fr')) {
      return Colors.blue;
    } else if (locationLower.contains('japan') ||
        locationLower.contains('jp')) {
      return Colors.red;
    } else if (locationLower.contains('singapore') ||
        locationLower.contains('sg')) {
      return Colors.red;
    } else if (locationLower.contains('australia') ||
        locationLower.contains('au')) {
      return Colors.blue;
    } else {
      return Colors.grey;
    }
  }

  String _getFlagEmoji(String location) {
    // Simple flag emoji mapping
    final locationLower = location.toLowerCase();
    if (locationLower.contains('us') ||
        locationLower.contains('united states')) {
      return '🇺🇸';
    } else if (locationLower.contains('uk') ||
        locationLower.contains('united kingdom')) {
      return '🇬🇧';
    } else if (locationLower.contains('germany') ||
        locationLower.contains('de')) {
      return '🇩🇪';
    } else if (locationLower.contains('france') ||
        locationLower.contains('fr')) {
      return '🇫🇷';
    } else if (locationLower.contains('japan') ||
        locationLower.contains('jp')) {
      return '🇯🇵';
    } else if (locationLower.contains('singapore') ||
        locationLower.contains('sg')) {
      return '🇸🇬';
    } else if (locationLower.contains('australia') ||
        locationLower.contains('au')) {
      return '🇦🇺';
    } else if (locationLower.contains('canada') ||
        locationLower.contains('ca')) {
      return '🇨🇦';
    } else if (locationLower.contains('netherlands') ||
        locationLower.contains('nl')) {
      return '🇳🇱';
    } else if (locationLower.contains('sweden') ||
        locationLower.contains('se')) {
      return '🇸🇪';
    } else {
      return '🌍';
    }
  }

  Color _getPingColor(String ping) {
    // Handle N/A or unknown ping values
    if (ping == 'N/A' || ping.isEmpty) {
      return Colors.grey;
    }

    // Color based on ping value
    final pingValue =
        int.tryParse(ping.replaceAll(RegExp(r'[^\d]'), '')) ?? 999;
    if (pingValue == 0 || pingValue == 999) {
      return Colors.grey; // Unknown or invalid ping
    } else if (pingValue < 50) {
      return Colors.green; // Excellent
    } else if (pingValue < 100) {
      return Colors.orange; // Good
    } else if (pingValue < 200) {
      return Colors.red; // Fair
    } else {
      return Colors.red.shade800; // Poor
    }
  }

  // Convert server service string to VpnProtocol enum
  VpnProtocol _getVpnProtocol(String service) {
    final serviceLower = service.toLowerCase();

    if (serviceLower.contains('openvpn')) {
      return VpnProtocol.openvpn;
    } else if (serviceLower.contains('wireguard')) {
      return VpnProtocol.wireguard;
    } else if (serviceLower.contains('cisco')) {
      // Fallback to OpenVPN for Cisco since Cisco service may not be available
      return VpnProtocol.cisco;
    } else if (serviceLower.contains('ikev2') ||
        serviceLower.contains('ike') ||
        serviceLower.contains('ipsec') ||
        serviceLower.contains('strongswan') ||
        serviceLower.contains('racoon')) {
      return VpnProtocol.ikev2;
    } else if (serviceLower.contains('v2ray')) {
      return VpnProtocol.v2ray;
    } else {
      // Default to OpenVPN if protocol is not recognized
      return VpnProtocol.openvpn;
    }
  }

  // Get protocol display name
  String _getProtocolDisplayName(VpnProtocol protocol) {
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

  // Enhanced tile layer builder with multiple options
  Widget _buildTileLayer() {
    String urlTemplate;

    switch (_selectedTileLayer) {
      case 'openstreetmap':
        urlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
        break;
      case 'satellite':
        urlTemplate =
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
        break;
      case 'dark':
        urlTemplate =
            'https://tiles.stadiamaps.com/tiles/alidade_smooth_dark/{z}/{x}/{y}{r}.png';
        break;
      case 'terrain':
        urlTemplate =
            'https://stamen-tiles.a.ssl.fastly.net/terrain/{z}/{x}/{y}.jpg';
        break;
      default:
        urlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    }

    return TileLayer(
      urlTemplate: urlTemplate,
      maxZoom: 4, // Match map zoom level for performance
      minZoom: 4, // Match map zoom level for performance
      userAgentPackageName: 'com.megavpn.app',
      tileProvider: NetworkTileProvider(silenceExceptions: true),
    );
  }

  Widget _buildSimpleHomeContent() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.grey.shade900,
            Colors.grey.shade800,
            Colors.grey.shade900,
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _buildSimpleHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Column(
                  children: [
                    // Welcome Section
                    _buildSimpleWelcomeSection(),
                    const SizedBox(height: 16),

                    // Main Connection Card
                    _buildSimpleMainConnectionCard(),
                    const SizedBox(height: 16),

                    // Server Selection Card
                    _buildSimpleServerCard(),
                    const SizedBox(height: 16),

                    // Stats Cards
                    _buildSimpleStatsCards(),
                    const SizedBox(height: 16),

                    // Action Buttons
                    _buildSimpleActionButtons(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          // Menu button - opens drawer
          GestureDetector(
            onTap: () => _showSimpleDrawer(),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: const Icon(Icons.menu, color: Colors.white, size: 18),
            ),
          ),

          const Spacer(),

          // Server/Globe button - opens server selection
          GestureDetector(
            onTap: _showServerSelection,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: const Icon(Icons.public, color: Colors.white, size: 18),
            ),
          ),

          const SizedBox(width: 8),

          // Premium/Crown button - opens profile
          GestureDetector(
            onTap: () => _navigateToSimpleScreen(2), // Profile screen
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: const Icon(
                Icons.workspace_premium,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleWelcomeSection() {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final l10n = AppLocalizations.of(context);
        final user = authProvider.user;
        final username = user?.username ?? authProvider.username ?? 'User';

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.blue.shade400, Colors.purple.shade400],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.person, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('welcome_back_simple'),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      username,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: user?.isPremium == true
                      ? Colors.amber.shade600
                      : Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  user?.isPremium == true ? l10n.t('premium') : l10n.t('basic'),
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSimpleMainConnectionCard() {
    return Consumer<VPNProvider>(
      builder: (context, vpnProvider, child) {
        final l10n = AppLocalizations.of(context);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: vpnProvider.isConnected
                ? Colors.green.withOpacity(0.1)
                : Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: vpnProvider.isConnected
                  ? Colors.green.withOpacity(0.2)
                  : Colors.white.withOpacity(0.2),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              // Status indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: vpnProvider.isConnected
                          ? Colors.green.shade500
                          : Colors.red.shade500,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    vpnProvider.isConnected
                        ? l10n.t('connected')
                        : l10n.t('disconnected'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: vpnProvider.isConnected
                          ? Colors.green.shade400
                          : Colors.red.shade400,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Connection button
              _buildSimpleConnectionButton(),
              const SizedBox(height: 16),

              // Connection info
              if (vpnProvider.isConnected) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.green.shade600.withOpacity(0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield,
                        color: Colors.green.shade400,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your connection is secure',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade400,
                              ),
                            ),
                            Text(
                              'All your data is encrypted',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.green.shade300,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade700.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.grey.shade400,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('ready_to_connect'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade300,
                              ),
                            ),
                            Text(
                              l10n.t('select_server_tap_connect'),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSimpleStatusCard(
    String title,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade400,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleServerCard() {
    return GestureDetector(
      onTap: _showServerSelection,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: Icon(Icons.public, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.t('server_location'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedServer == 'Select server'
                        ? l10n.t('select_a_server')
                        : _selectedServer,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: Colors.grey.shade400,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleStatsCards() {
    return Consumer2<AuthProvider, VPNProvider>(
      builder: (context, authProvider, vpnProvider, child) {
        final l10n = AppLocalizations.of(context);
        final user = authProvider.user;

        return Row(
          children: [
            Expanded(
              child: _buildSimpleStatCard(
                l10n.t('sessions'),
                '${user?.totalConnections ?? 0}',
                Icons.timeline,
                Colors.purple.shade600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildSimpleStatCard(
                l10n.t('total_time'),
                user?.formattedTotalConnectionTime ?? '0h 0m',
                Icons.access_time,
                Colors.teal.shade600,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSimpleStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleActionButtons() {
    return const SizedBox.shrink(); // Empty widget - no action buttons
  }

  Widget _buildSimpleActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade700),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleConnectionSection() {
    return Consumer<VPNProvider>(
      builder: (context, vpnProvider, child) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.grey.shade800,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade700),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Connection Button
              _buildSimpleConnectionButton(),
              const SizedBox(height: 20),

              // Connection Info
              if (vpnProvider.isConnected) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.green.shade600.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: Colors.green.shade600,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('connected_successfully'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade600,
                              ),
                            ),
                            Text(
                              l10n.t('connection_secure'),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green.shade400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade700,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.grey.shade400,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ready to Connect',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade300,
                              ),
                            ),
                            Text(
                              'Select a server and tap to connect',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSimpleQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Actions',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildSimpleQuickActionButton(
                'Settings',
                Icons.settings,
                Colors.blue.shade600,
                () => _navigateToSimpleScreen(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSimpleQuickActionButton(
                'Profile',
                Icons.person,
                Colors.purple.shade600,
                () => _navigateToSimpleScreen(2),
              ),
            ),
            // Store button - HIDDEN
            // const SizedBox(width: 12),
            // Expanded(
            //   child: _buildSimpleQuickActionButton(
            //     'Store',
            //     Icons.store,
            //     Colors.amber.shade600,
            //     () {
            //       Navigator.push(
            //         context,
            //         MaterialPageRoute(
            //           builder: (context) => const StoreScreen(),
            //         ),
            //       );
            //     },
            //   ),
            // ),
          ],
        ),
      ],
    );
  }

  Widget _buildSimpleQuickActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade700),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleConnectionButton() {
    final vpn = Provider.of<VPNProvider>(context);
    final isConnected = vpn.isConnected;
    final isLoading = vpn.isConnecting || vpn.isDisconnecting;

    return GestureDetector(
      onTap: _toggleConnection,
      child: SizedBox(
        width: double.infinity,
        height: 200,

        child: Column(
          children: [
            // Status text

            // Lottie Animation
            Expanded(
              child: Center(
                child: isLoading
                    ? lottie.Lottie.asset(
                        'assets/animations/loading.json',
                        width: 200,
                        height: 200,
                        fit: BoxFit.contain,
                        repeat: true,
                      )
                    : isConnected
                    ? lottie.Lottie.asset(
                        'assets/animations/connected.json',
                        width: 200,
                        height: 200,
                        fit: BoxFit.contain,
                        repeat: true,
                      )
                    : lottie.Lottie.asset(
                        'assets/animations/connect.json',
                        width: 200,
                        height: 200,
                        fit: BoxFit.contain,
                        repeat: true,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSimpleDrawer() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey.shade900,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            // Menu items
            _buildSimpleMenuItem(l10n.t('settings'), Icons.settings, () {
              Navigator.pop(context);
              _navigateToSimpleScreen(1);
            }),
            _buildSimpleMenuItem(l10n.t('profile'), Icons.person, () {
              Navigator.pop(context);
              _navigateToSimpleScreen(2);
            }),
            _buildSimpleMenuItem(
              l10n.t('notifications'),
              Icons.notifications,
              () {
                Navigator.pop(context);
                _navigateToSimpleScreen(3);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleMenuItem(String title, IconData icon, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _navigateToSimpleScreen(int index) {
    switch (index) {
      case 1:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SettingsScreen()),
        );
        break;
      case 2:
        _showSimpleProfile();
        break;
      case 3:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const NotificationScreen()),
        );
        break;
    }
  }

  void _switchToCurrentTheme() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('appTheme', 'current');
    setState(() {
      _appTheme = 'current';
    });
  }

  void _showMinimalProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );
  }

  void _showSimpleProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );
  }

  void _showLogoutDialog(
    BuildContext context,
    AuthProvider authProvider,
  ) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.grey.shade800,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            l10n.t('logout'),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          content: Text(
            l10n.t('logout_confirm'),
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                l10n.t('cancel'),
                style: TextStyle(color: Colors.grey.shade400),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(l10n.t('logout')),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      await authProvider.logout();
      if (context.mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  Future<void> _showMinimalServerSelection() async {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog.fullscreen(
          backgroundColor: Colors.white,
          child: SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 22),
                        color: Colors.grey.shade700,
                      ),
                      Text(
                        l10n.t('select_server'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                // Protocol selector
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _getAvailableProtocols().map((protocol) {
                        final isSelected = _selectedProtocol == protocol;
                        return GestureDetector(
                          onTap: () {
                            debugPrint(
                              '🧩 [MINIMAL_PROTOCOL_SELECT] protocol=$protocol (was=$_selectedProtocol) filteredServers(before)=${_filteredServers.length}',
                            );
                            setDialogState(() {
                              _selectedProtocol = protocol;
                              _filteredServers = _getFilteredServers();
                            });
                            debugPrint(
                              '🧩 [MINIMAL_PROTOCOL_SELECT] protocol=$_selectedProtocol filteredServers(after)=${_filteredServers.length}',
                            );
                            _updateServerMarkers();
                            _saveLastSelectedServerAndProtocol();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.blue.shade600
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.blue.shade600
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Text(
                              protocol.name.toUpperCase(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Server count
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Icon(Icons.dns, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 8),
                      Text(
                        '${_filteredServers.length} ${l10n.t('servers_available')}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Server list
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: _filteredServers.length,
                    itemBuilder: (context, index) {
                      final server = _filteredServers[index];
                      final name = _serverName(server);
                      final location = _serverLocation(server);
                      final isSelected = _selectedServer == name;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.blue.shade50
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? Colors.blue.shade300
                                : Colors.grey.shade200,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: ListTile(
                          onTap: () {
                            debugPrint(
                              '🖱️ [MINIMAL_SERVER_SELECT] tap index=$index name=$name protocol=$_selectedProtocol id=${server.id} hostname=${server.hostname} ip=${server.ipAddresses} gateway=${server.gateway} tunnel=${server.tunnel} type=${server.type} config=${(server.config ?? '').toString().isNotEmpty ? 'present(${(server.config ?? '').toString().length})' : 'empty'}',
                            );
                            setDialogState(() {
                              _selectedServer = name;
                              _selectedServerData = server;
                            });
                            _saveLastSelectedServerAndProtocol();
                            Navigator.pop(context);
                          },
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.blue.shade100
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.blue.shade300
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Icon(
                              Icons.dns,
                              color: isSelected
                                  ? Colors.blue.shade600
                                  : Colors.grey.shade600,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.blue.shade700
                                  : Colors.black87,
                            ),
                          ),
                          subtitle: Text(
                            location,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle,
                                  color: Colors.blue.shade600,
                                  size: 22,
                                )
                              : Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey.shade400,
                                  size: 20,
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showSimpleServerSelection() async {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.grey.shade900,
                  Colors.black,
                  Colors.grey.shade900,
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Modern Header
                  _buildModernServerHeader(setDialogState),

                  // Search and Filter Section
                  _buildModernSearchSection(setDialogState),

                  // Protocol Tabs
                  _buildModernProtocolTabs(setDialogState),

                  // Server List with Enhanced UI
                  Expanded(child: _buildModernServerList(setDialogState)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModernServerHeader(StateSetter setDialogState) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade900,
            Colors.purple.shade900,
            Colors.indigo.shade900,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Row with Close and Title
          Row(
            children: [
              // Close Button with Glass Effect
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Title Section
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.public_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.t('server_selection'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.t('choose_optimal_server'),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.8),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              // Connection Status Indicator
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.t('secure'),
                      style: const TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernSearchSection(StateSetter setDialogState) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade800.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade700.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: Colors.grey.shade400, size: 26),
          const SizedBox(width: 18),
          Expanded(
            child: TextField(
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: l10n.t('search_servers_hint'),
                hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              Icons.filter_list_rounded,
              color: Colors.blue.shade300,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernProtocolTabs(StateSetter setDialogState) {
    final Set<Protocol> availableProtocols = _getAvailableProtocols();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: availableProtocols.length,
        itemBuilder: (context, index) {
          final protocol = availableProtocols.elementAt(index);
          final isSelected = _selectedProtocol == protocol;

          return Container(
            margin: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setDialogState(() {
                  _selectedProtocol = protocol;
                  _filteredServers = _getFilteredServers();
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? LinearGradient(
                          colors: [
                            Colors.blue.shade600,
                            Colors.purple.shade600,
                          ],
                        )
                      : null,
                  color: isSelected
                      ? null
                      : Colors.grey.shade800.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? Colors.blue.shade400
                        : Colors.grey.shade700,
                    width: 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.blue.withOpacity(0.2),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getProtocolIcon(protocol),
                      color: isSelected ? Colors.white : Colors.grey.shade400,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      protocol.name.toUpperCase(),
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey.shade400,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildModernServerList(StateSetter setDialogState) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: ListView.builder(
        itemCount: _filteredServers.length,
        itemBuilder: (context, index) {
          final server = _filteredServers[index];
          final isSelected = _selectedServer == _serverName(server);

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: () async {
                final selectedName = _serverName(server);
                debugPrint(
                  '🖱️ [SERVER_SELECT] tap index=$index name=$selectedName protocol=$_selectedProtocol id=${server.id} hostname=${server.hostname} ip=${server.ipAddresses} gateway=${server.gateway} tunnel=${server.tunnel} type=${server.type} config=${(server.config ?? '').toString().isNotEmpty ? 'present(${(server.config ?? '').toString().length})' : 'empty'}',
                );
                setDialogState(() {
                  _selectedServer = selectedName;
                  _selectedServerData = server;
                });

                // Save selection and close dialog
                _saveLastSelectedServerAndProtocol();
                Navigator.pop(context);

                // Connect to the selected server
                try {
                  debugPrint(
                    '🚀 [SERVER_SELECT] connecting now: name=$selectedName protocol=$_selectedProtocol',
                  );
                  await _connectSelected();
                } catch (e) {
                  // Show error message if connection fails
                  if (mounted) {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(l10n.t('connection_error')),
                        content: Text(
                          '${l10n.t('failed_to_connect')}: ${e.toString()}',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(l10n.t('ok')),
                          ),
                        ],
                      ),
                    );
                  }
                }
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.blue.shade600.withOpacity(0.2),
                            Colors.purple.shade600.withOpacity(0.2),
                          ],
                        )
                      : null,
                  color: isSelected
                      ? null
                      : Colors.grey.shade800.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? Colors.blue.shade400
                        : Colors.grey.shade700.withOpacity(0.3),
                    width: isSelected ? 2 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                    if (isSelected)
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.2),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                  ],
                ),
                child: Row(
                  children: [
                    // Country Flag/Icon
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Icon(
                        Icons.public_rounded,
                        color: Colors.blue.shade300,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Server Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _serverName(server),
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : Colors.grey.shade200,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _serverLocation(server),
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white.withOpacity(0.8)
                                  : Colors.grey.shade400,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Connection Status
                    Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green.withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            '${(server.rate ?? 0).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: isSelected
                              ? Colors.blue.shade400
                              : Colors.grey.shade500,
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSimpleProtocolSelector(StateSetter setDialogState) {
    final Set<Protocol> availableProtocols = _getAvailableProtocols();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.security, color: Colors.blue.shade400, size: 20),
              const SizedBox(width: 8),
              Text(
                'Protocol',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: availableProtocols.map((protocol) {
              return Expanded(
                child: _buildSimpleProtocolOption(
                  protocol.name,
                  _getProtocolIcon(protocol),
                  protocol,
                  setDialogState,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleProtocolOption(
    String name,
    IconData icon,
    Protocol value,
    StateSetter setDialogState,
  ) {
    final isSelected = _selectedProtocol == value;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedProtocol = value;
          // Force recalculation of filtered servers
          _filteredServers = _getFilteredServers();
        });
        // Sync with ProtocolProvider
        context.read<ProtocolProvider>().setProtocol(value);
        
        _updateServerMarkers(); // Update map markers to reflect protocol filter
        _saveLastSelectedServerAndProtocol(); // Save selection
        setDialogState(() {}); // Rebuild the modal content
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue.shade600 : Colors.grey.shade700,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.blue.shade400 : Colors.grey.shade600,
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : Colors.grey.shade400,
              size: 16,
            ),
            const SizedBox(height: 4),
            Text(
              name,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey.shade300,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleServerList(StateSetter setDialogState) {
    if (_dataLoading) {
      return Container(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
            ),
            const SizedBox(height: 16),
            Text(
              'Loading servers...',
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (_filteredServers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade800,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.public_off,
                size: 48,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No servers available',
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your connection',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _filteredServers.length,
      itemBuilder: (context, index) {
        final server = _filteredServers[index];
        final name = _serverName(server);
        final location = _serverLocation(server);
        final isSelected = _selectedServer == name;
        final ping = _serverPing(server);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.blue.shade600 : Colors.grey.shade800,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? Colors.blue.shade400 : Colors.grey.shade700,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isSelected
                    ? Colors.blue.shade200
                    : Colors.black.withOpacity(0.2),
                blurRadius: isSelected ? 8 : 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setDialogState(() {
                  _selectedServer = name;
                  _selectedServerData = server;
                });
                setState(() {
                  _selectedServer = name;
                  _selectedServerData = server;
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Country flag/icon
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withOpacity(0.2)
                            : Colors.grey.shade700,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.white.withOpacity(0.3)
                              : Colors.grey.shade600,
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.public,
                        color: isSelected ? Colors.white : Colors.grey.shade400,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Server info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? Colors.white : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            location,
                            style: TextStyle(
                              fontSize: 14,
                              color: isSelected
                                  ? Colors.white.withOpacity(0.8)
                                  : Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Ping indicator
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withOpacity(0.2)
                            : Colors.grey.shade700,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        ping,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Selection indicator
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.white
                              : Colors.grey.shade400,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.blue,
                              size: 16,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Simplified map controls - only essential features
  Widget _buildMapControls() {
    return Positioned(
      bottom: 120, // Above the bottom navigation and server selector
      right: 16,
      child: Column(
        children: [
          // Ping refresh button
          FloatingActionButton.small(
            heroTag: "ping_button",
            onPressed: _isPingingServers ? null : _startPingingServers,
            backgroundColor: Colors.white,
            foregroundColor: _isPingingServers ? Colors.grey : Colors.green,
            child: _isPingingServers
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.network_ping, size: 20),
          ),
          const SizedBox(height: 12),
          // Location button - most important control
          FloatingActionButton.small(
            heroTag: "location_button",
            onPressed: _isGettingLocation ? null : _getUserCurrentLocation,
            backgroundColor: Colors.white,
            foregroundColor: Colors.blue,
            child: _isGettingLocation
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location, size: 20),
          ),
        ],
      ),
    );
  }

  // ========== MINIMAL THEME WIDGETS ==========

  Widget _buildMinimalHomeContent() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _buildMinimalHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    _buildMinimalConnectionButton(),
                    const SizedBox(height: 32),
                    _buildMinimalServerInfo(),
                    const SizedBox(height: 24),
                    _buildMinimalStats(),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalHeader() {
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l10n.t('app_name'),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: _showMinimalProfile,
                icon: const Icon(Icons.person_outline, size: 22),
                color: Colors.grey.shade700,
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const NotificationScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_outlined, size: 22),
                color: Colors.grey.shade700,
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SettingsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined, size: 22),
                color: Colors.grey.shade700,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalConnectionButton() {
    final l10n = AppLocalizations.of(context);

    return Consumer<VPNProvider>(
      builder: (context, vpn, child) {
        final isConnected = vpn.isConnected;
        final color = isConnected ? Colors.green : Colors.blue;

        return Column(
          children: [
            GestureDetector(
              onTap: _isLoading ? null : _toggleConnection,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.shade50,
                  border: Border.all(color: color.shade200, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: color.shade600,
                          strokeWidth: 3,
                        ),
                      )
                    : Icon(
                        isConnected ? Icons.power_off : Icons.power,
                        size: 64,
                        color: color.shade600,
                      ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              isConnected ? l10n.t('connected') : l10n.t('disconnected'),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color.shade700,
              ),
            ),
            if (isConnected)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.t('connection_secure'),
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMinimalServerInfo() {
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.public, color: Colors.grey.shade700, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('server'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedServer ?? l10n.t('please_select_server'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _showServerSelection,
                icon: const Icon(Icons.chevron_right),
                color: Colors.grey.shade600,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.grey.shade300, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.security, color: Colors.grey.shade700, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('protocol'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selectedProtocol.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalStats() {
    final l10n = AppLocalizations.of(context);

    return Consumer<VPNProvider>(
      builder: (context, vpn, child) {
        final isConnected = vpn.isConnected;
        final statusText = vpn.getStatusText();

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildMinimalStatItem(
                Icons.security,
                l10n.t('protected'),
                isConnected ? l10n.t('yes') : l10n.t('no'),
                isConnected ? Colors.green : Colors.grey,
              ),
              Container(width: 1, height: 40, color: Colors.grey.shade300),
              _buildMinimalStatItem(
                Icons.vpn_lock,
                l10n.t('status'),
                statusText,
                isConnected ? Colors.green : Colors.grey,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMinimalStatItem(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Icon(
          icon,
          color: color == Colors.green
              ? Colors.green.shade600
              : Colors.grey.shade600,
          size: 28,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  // ========== END MINIMAL THEME WIDGETS ==========

  @override
  Widget build(BuildContext context) {
    // For minimal theme, return the minimal content
    if (_appTheme == 'minimal') {
      return _buildMinimalHomeContent();
    }

    // For simple theme, return the simple content directly without Scaffold
    if (_appTheme == 'simple') {
      return _buildSimpleHomeContent();
    }

    // For current theme, use the full Scaffold with bottom navigation
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _getCurrentScreen()),

      bottomNavigationBar: Consumer<VPNProvider>(
        builder: (context, vpn, child) {
          return BottomNavigationWidget(
            currentScreenIndex: _currentScreenIndex,
            isConnected: vpn.isConnected,
            isLoading: _isLoading,
            selectedServer: _selectedServer,
            selectedProtocol: () {
              final vpn = Provider.of<VPNProvider>(context);
              final hasConnection = vpn.currentConnection != null;

              // Always show the selected protocol when a server is selected
              // Only show connection protocol when no server is selected
              final protocol = _selectedServerData != null
                  ? _selectedProtocol.name
                  : (hasConnection
                        ? _getProtocolDisplayName(
                            vpn.currentConnection!.protocol,
                          )
                        : _selectedProtocol.name);

              return protocol;
            }(),
            killSwitchEnabled: _killSwitchEnabled,
            onServerSelection: _showServerSelection,
            onToggleConnection: _toggleConnection,
            onNavigateToScreen: _navigateToScreen,
          );
        },
      ),
    );
  }

  /// Animate map smoothly to selected server location
  Future<void> _animateMapToServer() async {
    // Skip map animations in minimal theme (no map widget)
    if (_appTheme == 'minimal') return;

    if (_selectedServerData == null) return;

    final location = _serverLocation(_selectedServerData!);
    final coordinates = _getLocationCoordinates(location, _selectedServerData!);

    if (coordinates != null) {
      // Get current map center for smooth animation calculation
      final currentCenter = _isMapInitialized
          ? _mapController.camera.center
          : const LatLng(-6.2088, 106.8456);

      // Create smooth animation using custom interpolation
      await _animateMapToLocation(
        from: currentCenter,
        to: coordinates,
        targetZoom: 3.0,
        duration: const Duration(milliseconds: 600), // Faster animation
      );
    }
  }

  /// Animate map smoothly back to stored user location
  Future<void> _animateMapToUserLocation() async {
    // Use stored user location (much faster and more reliable)
    LatLng targetLocation;

    if (_userLocation != null) {
      targetLocation = _userLocation!;
    } else {
      // Fallback to Jakarta if no stored location
      targetLocation = const LatLng(-6.2088, 106.8456);
    }

    // Get current map center for smooth animation calculation
    final currentCenter = _isMapInitialized
        ? _mapController.camera.center
        : const LatLng(-6.2088, 106.8456);

    // Create smooth animation back to stored user location
    await _animateMapToLocation(
      from: currentCenter,
      to: targetLocation,
      targetZoom: _userLocation != null ? 2.5 : 2.0,
      duration: const Duration(milliseconds: 600), // Faster animation
    );
  }

  /// Custom smooth map animation with easing
  Future<void> _animateMapToLocation({
    required LatLng from,
    required LatLng to,
    required double targetZoom,
    required Duration duration,
  }) async {
    const int steps = 30; // 30 FPS animation (faster with fewer steps)
    final int totalSteps = (duration.inMilliseconds / (1000 / steps)).round();

    // Calculate distance for adaptive animation speed
    final double distance = _calculateMapDistance(from, to);
    final bool isLongDistance = distance > 1000; // More than 1000km

    // Adjust animation duration based on distance (reduced multiplier for speed)
    final Duration adjustedDuration = isLongDistance
        ? Duration(
            milliseconds: (duration.inMilliseconds * 1.2).round(),
          ) // Reduced from 1.5x to 1.2x
        : duration;

    final int adjustedTotalSteps =
        (adjustedDuration.inMilliseconds / (1000 / steps)).round();

    for (int i = 0; i <= adjustedTotalSteps; i++) {
      if (!mounted) break;

      // Use easeInOutCubic for smooth animation
      final double progress = _easeInOutCubic(i / adjustedTotalSteps);

      // Interpolate between start and end coordinates
      final double lat =
          from.latitude + (to.latitude - from.latitude) * progress;
      final double lng =
          from.longitude + (to.longitude - from.longitude) * progress;

      // Interpolate zoom level with slight zoom out for long distances
      final double currentZoom = _isMapInitialized
          ? _mapController.camera.zoom
          : 4.0;
      double intermediateZoom = targetZoom;

      // For long distances, zoom out in the middle of animation for better visual effect
      if (isLongDistance && progress > 0.2 && progress < 0.8) {
        intermediateZoom = math.min(currentZoom - 0.5, targetZoom - 1.0);
      }

      final double zoom =
          currentZoom + (intermediateZoom - currentZoom) * progress;

      // Move map to interpolated position
      _safeMapMove(LatLng(lat, lng), zoom);

      // Wait for next frame
      await Future.delayed(Duration(milliseconds: (1000 / steps).round()));
    }
  }

  /// Calculate distance between two map coordinates (in kilometers)
  double _calculateMapDistance(LatLng point1, LatLng point2) {
    const double earthRadius = 6371;

    final double dLat = (point2.latitude - point1.latitude) * (math.pi / 180);
    final double dLon = (point2.longitude - point1.longitude) * (math.pi / 180);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(point1.latitude * (math.pi / 180)) *
            math.cos(point2.latitude * (math.pi / 180)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  /// Easing function for smooth animation
  double _easeInOutCubic(double t) {
    if (t < 0.5) {
      return 4 * t * t * t;
    } else {
      return 1 - 4 * (1 - t) * (1 - t) * (1 - t);
    }
  }

  /// Store user location to SharedPreferences for persistence
  Future<void> _storeUserLocation(LatLng location) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('user_latitude', location.latitude);
      await prefs.setDouble('user_longitude', location.longitude);
    } catch (e) {
      // Error storing user location
    }
  }

  /// Load stored user location from SharedPreferences
  Future<void> _loadStoredUserLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final latitude = prefs.getDouble('user_latitude');
      final longitude = prefs.getDouble('user_longitude');

      if (latitude != null && longitude != null) {
        final storedLocation = LatLng(latitude, longitude);
        setState(() {
          _userLocation = storedLocation;
        });
      }
    } catch (e) {
      // Error loading stored user location
    }
  }

  /// Build Virtual Travel Widget (Floating Button) - HIDDEN
  // Widget _buildVirtualTravelWidget() {
  //   return Positioned(
  //     top: 100, // Below the top status bar
  //     right: 16,
  //     child: Consumer2<AuthProvider, VPNProvider>(
  //       builder: (context, authProvider, vpnProvider, child) {
  //         // Check if virtual travel feature is enabled for current environment
  //         // Only log once to prevent console spam
  //         if (!EnvironmentConfig.showVirtualTravelFeature) {
  //           return const SizedBox.shrink(); // Hide the button completely
  //         }

  //         final user = authProvider.user;
  //         final visitedCountries = _getVisitedCountriesCount(user);
  //         final currentCountry = _getCurrentVirtualCountry(vpnProvider);
  //         final isConnected = vpnProvider.isConnected;

  //         return FloatingActionButton.extended(
  //           heroTag: "virtual_travel_button",
  //           onPressed: () {
  //             Navigator.push(
  //               context,
  //               MaterialPageRoute(
  //                 builder: (context) => const VirtualTravelScreen(),
  //               ),
  //             );
  //           },
  //           backgroundColor: Colors.white,
  //           foregroundColor: isConnected
  //               ? Colors.green.shade600
  //               : Colors.blue.shade600,
  //           elevation: 4,
  //           icon: Icon(Icons.flight_takeoff, size: 20),
  //           label: Text(
  //             currentCountry != null
  //                 ? '$visitedCountries • $currentCountry'
  //                 : '$visitedCountries Countries',
  //             style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
  //           ),
  //         );
  //       },
  //     ),
  //   );
  // }

  /// Get visited countries count for travel widget
  int _getVisitedCountriesCount(user) {
    if (user?.serverUsageCount == null) return 0;
    return user.serverUsageCount.keys
        .map<String>((server) => _getCountryCodeFromServer(server))
        .toSet()
        .length;
  }

  /// Get current virtual country from VPN connection
  String? _getCurrentVirtualCountry(VPNProvider vpnProvider) {
    if (!vpnProvider.isConnected || vpnProvider.currentConnection == null) {
      return null;
    }

    final countryCode = _getCountryCodeFromServer(
      vpnProvider.currentConnection!.name,
    );
    return _getCountryNameFromCode(countryCode);
  }

  /// Get country code from server name for travel system
  String _getCountryCodeFromServer(String serverName) {
    // Extract country code from server name (e.g., "US-NewYork" -> "US")
    if (serverName.contains('-')) {
      return serverName.split('-').first;
    }

    // Map common server names to country codes
    final serverCountryMap = {
      'United States': 'US',
      'United Kingdom': 'UK',
      'Germany': 'DE',
      'France': 'FR',
      'Japan': 'JP',
      'Canada': 'CA',
      'Australia': 'AU',
      'Netherlands': 'NL',
      'Singapore': 'SG',
      'Sweden': 'SE',
    };

    return serverCountryMap[serverName] ?? 'US';
  }

  /// Get country name from country code
  String _getCountryNameFromCode(String countryCode) {
    final countryNames = {
      'US': 'United States',
      'UK': 'United Kingdom',
      'DE': 'Germany',
      'FR': 'France',
      'JP': 'Japan',
      'CA': 'Canada',
      'AU': 'Australia',
      'NL': 'Netherlands',
      'SG': 'Singapore',
      'SE': 'Sweden',
    };

    return countryNames[countryCode] ?? 'Unknown';
  }
}

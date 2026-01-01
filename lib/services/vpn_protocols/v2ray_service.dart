import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_v2ray/flutter_v2ray.dart';
import 'base_vpn_service.dart';

class V2RayService extends BaseVPNService {
  late FlutterV2ray _v2rayPlugin;

  bool _isInitialized = false;
  V2RayStatus _currentStatus = V2RayStatus();

  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Periodic status check timer - polls native service every 2 seconds
  Timer? _statusCheckTimer;

  String get serviceName => 'V2Ray Service';

  @override
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  @override
  bool get isInitialized => _isInitialized;

  @override
  Future<void> initialize() async {
    try {
      debugPrint('🚀 Initializing V2Ray Service...');

      // Create FlutterV2ray instance with status callback
      // We use callback ONLY for traffic stats, NOT for connection status
      _v2rayPlugin = FlutterV2ray(
        onStatusChanged: (status) {
          _currentStatus = status; // Store for traffic stats only
        },
      );

      // Initialize V2Ray service
      await _v2rayPlugin.initializeV2Ray();

      _isInitialized = true;
      debugPrint('✅ V2Ray Service initialized');

      // Check initial connection state (will start polling if connected)
      await _checkConnectionStatus();
    } catch (e) {
      debugPrint('❌ V2Ray Service initialization failed: $e');
      _isInitialized = false;
      rethrow;
    }
  }

  /// SINGLE SOURCE OF TRUTH - Check if V2Ray service is actually running
  Future<bool> _isV2RayReallyConnected() async {
    try {
      debugPrint('🔍 V2Ray: Calling native isV2RayActive()...');
      const channel = MethodChannel('com.megavpn.vpn');
      final result = await channel.invokeMethod('isV2RayActive');
      final isActive = result == true;
      debugPrint('🔍 V2Ray: Native returned: $isActive');
      return isActive;
    } catch (e) {
      debugPrint('⚠️ Error checking V2Ray service: $e');
      return false;
    }
  }

  /// Check connection status and emit to stream
  Future<void> _checkConnectionStatus() async {
    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    debugPrint('🔍 V2Ray: Checking connection status...');

    final isConnected = await _isV2RayReallyConnected();

    debugPrint('🔍 V2Ray: isConnected = $isConnected');

    if (isConnected) {
      debugPrint('✅ V2Ray: Service IS running - reporting CONNECTED');

      // Connected - keep polling to detect disconnection
      if (_statusCheckTimer == null || !_statusCheckTimer!.isActive) {
        _startStatusPolling();
      }
      debugPrint('🔍 V2Ray: Adding connected status');
      _statusController.add({
        'status': 'connected',
        'connected': true,
        'duration': _currentStatus.duration,
        'upload': _currentStatus.upload,
        'download': _currentStatus.download,
        'uploadSpeed': _currentStatus.uploadSpeed,
        'downloadSpeed': _currentStatus.downloadSpeed,
      });
    } else {
      debugPrint('❌ V2Ray: Service NOT running - reporting DISCONNECTED');

      // Disconnected - stop polling to save battery
      _stopStatusPolling();

      _statusController.add({
        'status': 'disconnected',
        'connected': false,
        'duration': '00:00:00',
        'upload': '0',
        'download': '0',
        'uploadSpeed': 0,
        'downloadSpeed': 0,
      });
    }

    debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
  }

  /// Start polling native service every 2 seconds
  void _startStatusPolling() {
    _statusCheckTimer?.cancel();
    _statusCheckTimer = Timer.periodic(Duration(seconds: 2), (timer) async {
      await _checkConnectionStatus();
    });
  }

  /// Stop polling
  void _stopStatusPolling() {
    _statusCheckTimer?.cancel();
    _statusCheckTimer = null;
  }

  @override
  Future<void> connect({Map<String, dynamic>? config}) async {
    try {
      debugPrint('🚀 V2Ray Service: Starting connection...');

      if (config == null) {
        throw Exception('V2Ray configuration is required');
      }

      // Set connecting state and start polling to detect when connection establishes
      _statusController.add({'status': 'connecting', 'connected': false});
      _startStatusPolling();

      // Extract V2Ray configuration
      final externalUser = config['RasExternalUser'] as String?;
      final vmessLink = config['vmess_link'] as String?;
      final v2rayConfigJson =
          config['v2ray_config'] as String? ?? config['config'] as String?;
      final serverName =
          config['server_name'] ?? config['RasTitle'] ?? 'V2Ray Server';

      String? shareUrl;
      dynamic v2rayConfig;

      // Priority: RasExternalUser > vmess_link > v2ray_config
      if (externalUser != null && externalUser.isNotEmpty) {
        if (externalUser.startsWith('vless://') ||
            externalUser.startsWith('vmess://') ||
            externalUser.startsWith('trojan://') ||
            externalUser.startsWith('ss://')) {
          shareUrl = externalUser;
          debugPrint(
            '📋 Using RasExternalUser: ${shareUrl.substring(0, 50)}...',
          );
        }
      }

      if (shareUrl == null && vmessLink != null && vmessLink.isNotEmpty) {
        shareUrl = vmessLink;
        debugPrint('📋 Using vmess_link: ${shareUrl.substring(0, 50)}...');
      }

      // Parse share URL to V2Ray configuration
      if (shareUrl != null) {
         try {
          final parser = FlutterV2ray.parseFromURL(shareUrl);
          v2rayConfig = parser.getFullConfiguration();
         } catch (e) {
          debugPrint('❌ Failed to parse share URL: $e');
          throw Exception('Failed to parse V2Ray share URL: $e');
        }
      } else if (v2rayConfigJson != null && v2rayConfigJson.isNotEmpty) {
        // Use direct JSON config
        v2rayConfig = v2rayConfigJson;
        debugPrint('📋 Using direct V2Ray JSON config');
      } else {
        throw Exception('No valid V2Ray configuration found');
      }

      // Start V2Ray connection
      await _v2rayPlugin.startV2Ray(
        remark: serverName,
        config: v2rayConfig,
        proxyOnly: false, // Full VPN mode
      );

   

      // WAIT until V2Ray service is actually running (up to 10 seconds)
      for (int i = 0; i < 50; i++) {
        await Future.delayed(Duration(milliseconds: 200));

        final isConnected = await _isV2RayReallyConnected();
        if (isConnected) {
      
          // Report connected status immediately
          _statusController.add({
            'status': 'connected',
            'connected': true,
            'duration': _currentStatus.duration,
            'upload': _currentStatus.upload,
            'download': _currentStatus.download,
            'uploadSpeed': _currentStatus.uploadSpeed,
            'downloadSpeed': _currentStatus.downloadSpeed,
          });

          return; // Connection successful
        }
      }

 
      _stopStatusPolling();

      _statusController.add({
        'status': 'error',
        'connected': false,
        'error': 'Connection timeout - V2Ray service did not start',
      });

      throw Exception('V2Ray connection timeout');
    } catch (e) {
      debugPrint('❌ V2Ray Service: Connection failed - $e');

      // Stop polling on error
      _stopStatusPolling();

      _statusController.add({
        'status': 'error',
        'connected': false,
        'error': e.toString(),
      });
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      debugPrint('🔄 V2Ray Service: Disconnecting...');

      await _v2rayPlugin.stopV2Ray();

      // Stop polling to save battery
      _stopStatusPolling();

      _statusController.add({'status': 'disconnected', 'connected': false});

      debugPrint('✅ V2Ray Service: Disconnected successfully');
    } catch (e) {
      debugPrint('❌ V2Ray Service: Error disconnecting - $e');
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> getStatus() async {
    final isConnected = await _isV2RayReallyConnected();
    debugPrint('🔍 V2Ray: isConnected = $isConnected');
    if (isConnected) {
      return {
        'connected': true,
        'isConnected': true,
        'status': 'CONNECTED',
        'duration': _currentStatus.duration,
        'upload': _currentStatus.upload,
        'download': _currentStatus.download,
        'uploadSpeed': _currentStatus.uploadSpeed,
        'downloadSpeed': _currentStatus.downloadSpeed,
      };
    }

    return {
      'connected': false,
      'isConnected': false,
      'status': 'DISCONNECTED',
      'duration': '00:00:00',
      'upload': '0',
      'download': '0',
      'uploadSpeed': 0,
      'downloadSpeed': 0,
    };
  }

  Future<bool> isConnected() async {
    return await _isV2RayReallyConnected();
  }

  /// Force an immediate status check (called by VPN manager)
  Future<void> forceStatusCheck() async {
    await _checkConnectionStatus();
  }

  Future<void> dispose() async {
    try {
      _stopStatusPolling();
      await _statusController.close();
      _isInitialized = false;
      debugPrint('✅ V2Ray Service disposed');
    } catch (e) {
      debugPrint('⚠️ Error disposing V2Ray service: $e');
    }
  }

  Future<void> performInitialize() async {
    await initialize();
  }
}

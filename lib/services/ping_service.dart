import 'dart:async';
import 'dart:collection';
import 'dart:io';

class PingService {
  static final PingService _instance = PingService._internal();
  factory PingService() => _instance;
  PingService._internal();

  // Cache for ping results
  final Map<String, PingResult> _pingCache = {};
  final Map<String, Completer<PingResult>> _pendingPings = {};

  // Background ping management
  Timer? _backgroundTimer;
  List<Map<String, dynamic>> _backgroundServers = [];
  bool _isBackgroundRunning = false;
  final int _backgroundInterval =
      300; // seconds (5 minutes) - reduced frequency
  final int _maxConcurrentPings = 5;

  // Ping a server and return the result
  Future<PingResult> pingServer(
    String host, {
    int port = 80,
    int timeout = 5000,
  }) async {
    final cacheKey = '$host:$port';

    // Return cached result if available and not expired
    if (_pingCache.containsKey(cacheKey)) {
      final cached = _pingCache[cacheKey]!;
      if (DateTime.now().difference(cached.timestamp).inMinutes < 5) {
        return cached;
      }
    }

    // If ping is already in progress, wait for it
    if (_pendingPings.containsKey(cacheKey)) {
    
      return await _pendingPings[cacheKey]!.future;
    }

    // Start new ping
    final completer = Completer<PingResult>();
    _pendingPings[cacheKey] = completer;

    try {
      final result = await _performPing(host, port, timeout);

      // Cache the result
      _pingCache[cacheKey] = result;

      // Clean up old cache entries
      _cleanupCache();

      completer.complete(result);
    

      return result;
    } catch (e) {
      final errorResult = PingResult(
        host: host,
        port: port,
        latency: -1,
        status: PingStatus.error,
        error: e.toString(),
        timestamp: DateTime.now(),
      );

      completer.complete(errorResult);
     

      return errorResult;
    } finally {
      _pendingPings.remove(cacheKey);
    }
  }

  // Perform actual ping using socket connection
  Future<PingResult> _performPing(String host, int port, int timeout) async {
    final stopwatch = Stopwatch()..start();

    try {
      // Try to connect to the server
      final socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeout),
      );

      stopwatch.stop();
      final latency = stopwatch.elapsedMilliseconds;

      // Close the socket immediately
      await socket.close();

      return PingResult(
        host: host,
        port: port,
        latency: latency,
        status: PingStatus.success,
        timestamp: DateTime.now(),
      );
    } on SocketException catch (e) {
      stopwatch.stop();
      return PingResult(
        host: host,
        port: port,
        latency: -1,
        status: PingStatus.unreachable,
        error: e.message,
        timestamp: DateTime.now(),
      );
    } on TimeoutException catch (e) {
      stopwatch.stop();
      return PingResult(
        host: host,
        port: port,
        latency: timeout,
        status: PingStatus.timeout,
        error: e.message ?? 'Connection timeout',
        timestamp: DateTime.now(),
      );
    } catch (e) {
      stopwatch.stop();
      return PingResult(
        host: host,
        port: port,
        latency: -1,
        status: PingStatus.error,
        error: e.toString(),
        timestamp: DateTime.now(),
      );
    }
  }

  // Ping multiple servers concurrently
  Future<Map<String, PingResult>> pingMultipleServers(
    List<Map<String, dynamic>> servers, {
    int maxConcurrent = 10,
  }) async {
    final results = <String, PingResult>{};
    final semaphore = Semaphore(maxConcurrent);

    final futures = servers.map((server) async {
      await semaphore.acquire();
      try {
        final host = _extractHost(server);
        final port = _extractPort(server);

        if (host.isNotEmpty) {
          final result = await pingServer(host, port: port);
          results[server['RasID']?.toString() ?? host] = result;
        }
      } finally {
        semaphore.release();
      }
    });

    await Future.wait(futures);
    return results;
  }

  // Extract host from server data
  String _extractHost(Map<String, dynamic> server) {
    // Try different host fields
    String host =
        server['RasDomain']?.toString() ??
        server['RasIP']?.toString() ??
        server['domain']?.toString() ??
        server['ip']?.toString() ??
        server['address']?.toString() ??
        '';

    // Clean up host (remove protocol, path, etc.)
    host = host.replaceAll(RegExp(r'^https?://'), '');
    host = host.split('/').first;
    host = host.split(':').first;

    return host.trim();
  }

  // Extract port from server data
  int _extractPort(Map<String, dynamic> server) {
    final portStr =
        server['ServiceRemotePort']?.toString() ??
        server['remote_port']?.toString() ??
        server['port']?.toString() ??
        '80';

    return int.tryParse(portStr) ?? 80;
  }

  // Clean up old cache entries
  void _cleanupCache() {
    final now = DateTime.now();
    _pingCache.removeWhere((key, result) {
      return now.difference(result.timestamp).inMinutes > 10;
    });
  }

  // Clear all cached ping results
  void clearCache() {
    _pingCache.clear();}

  // Get cached ping result if available
  PingResult? getCachedPing(
    String host, {
    int port = 80,
    int maxAgeMinutes = 5,
  }) {
    final cacheKey = '$host:$port';
    final cached = _pingCache[cacheKey];

    if (cached != null &&
        DateTime.now().difference(cached.timestamp).inMinutes < maxAgeMinutes) {
      return cached;
    }

    return null;
  }

  // Start background ping service
  void startBackgroundPing(List<Map<String, dynamic>> servers) {
    // Only start if not already running to prevent multiple timers
    if (_isBackgroundRunning) {
     
      return;
    }
 

    _backgroundServers = servers;
    _isBackgroundRunning = true;

    // Start immediate ping
    _performBackgroundPing();

    // Schedule periodic pings
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer.periodic(Duration(seconds: _backgroundInterval), (
      _,
    ) {
      if (_isBackgroundRunning) {
      
        _performBackgroundPing();
      }
    });
  }

  // Stop background ping service
  void stopBackgroundPing() {
   
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
    _isBackgroundRunning = false;
  }

  // Perform background ping for all servers
  Future<void> _performBackgroundPing() async {
    if (!_isBackgroundRunning || _backgroundServers.isEmpty) return;

 

    // Process servers in batches to avoid overwhelming the network
    for (int i = 0; i < _backgroundServers.length; i += _maxConcurrentPings) {
      final batch = _backgroundServers
          .skip(i)
          .take(_maxConcurrentPings)
          .toList();

      // Ping servers in this batch concurrently
      final futures = batch.map((server) async {
        try {
          final host = _extractHost(server);
          if (host.isNotEmpty) {
            await pingServer(
              host,
              timeout: 3000,
            ); // Shorter timeout for background
          }
        } catch (e) {}
      });

      await Future.wait(futures);

      // Small delay between batches to prevent network congestion
      if (i + _maxConcurrentPings < _backgroundServers.length) {
        await Future.delayed(Duration(milliseconds: 500));
      }
    }

  
  }

  // Check if background service is running
  bool get isBackgroundRunning => _isBackgroundRunning;

  // Get all cached results
  Map<String, PingResult> get allCachedResults => Map.unmodifiable(_pingCache);
}

// Semaphore for limiting concurrent operations
class Semaphore {
  int _count;
  final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();

  Semaphore(this._count);

  Future<void> acquire() async {
    if (_count > 0) {
      _count--;
      return;
    }

    final completer = Completer<void>();
    _waitQueue.add(completer);
    return completer.future;
  }

  void release() {
    if (_waitQueue.isNotEmpty) {
      final completer = _waitQueue.removeFirst();
      completer.complete();
    } else {
      _count++;
    }
  }
}

// Ping result data class
class PingResult {
  final String host;
  final int port;
  final int latency; // -1 if failed
  final PingStatus status;
  final String? error;
  final DateTime timestamp;

  PingResult({
    required this.host,
    required this.port,
    required this.latency,
    required this.status,
    this.error,
    required this.timestamp,
  });

  bool get isSuccess => status == PingStatus.success;
  bool get isFailed => status != PingStatus.success;

  String get displayLatency {
    if (latency < 0) return 'N/A';
    return '${latency}ms';
  }

  String get statusText {
    switch (status) {
      case PingStatus.success:
        return 'Online';
      case PingStatus.timeout:
        return 'Timeout';
      case PingStatus.unreachable:
        return 'Unreachable';
      case PingStatus.error:
        return 'Error';
    }
  }

  @override
  String toString() {
    return 'PingResult(host: $host, latency: $displayLatency, status: $status)';
  }
}

enum PingStatus { success, timeout, unreachable, error }

import 'dart:async';

// Base interface for all VPN services
abstract class BaseVPNService {
  // Initialize the VPN service
  Future<void> initialize();
  
  // Connect to VPN
  Future<void> connect({Map<String, dynamic>? config});
  
  // Disconnect from VPN
  Future<void> disconnect();
  
  // Get current status
  Future<dynamic> getStatus();
  
  // Get status stream
  Stream<dynamic> get statusStream;
  
  // Check if service is initialized
  bool get isInitialized;
  
  // Dispose resources
  void dispose();
}

// Base implementation with common functionality
abstract class BaseVPNServiceImpl implements BaseVPNService {
  bool _isInitialized = false;
  
  @override
  bool get isInitialized => _isInitialized;
  
  @override
  Future<void> initialize() async {
    if (_isInitialized) return;
    await performInitialize();
    _isInitialized = true;
  }
  
  // Abstract method for protocol-specific initialization
  Future<void> performInitialize();
  
  @override
  void dispose() {
    // Default implementation - override if needed
  }
}

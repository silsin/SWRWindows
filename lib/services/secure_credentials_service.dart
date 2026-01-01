import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure Credentials Service
/// Handles secure storage and retrieval of VPN credentials
class SecureCredentialsService {
  static final SecureCredentialsService _instance =
      SecureCredentialsService._internal();
  factory SecureCredentialsService() => _instance;
  SecureCredentialsService._internal();

  // Secure storage instance
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // Storage keys
  static const String _usernameKey = 'vpn_username';
  static const String _passwordKey = 'vpn_password';
  static const String _credentialsHashKey = 'vpn_credentials_hash';

  /// Store VPN credentials securely
  Future<void> storeCredentials(String username, String password) async {
    try {
      // Store username and password separately
      await _secureStorage.write(key: _usernameKey, value: username);
      await _secureStorage.write(key: _passwordKey, value: password);

      // Store a hash of credentials for validation
      final credentialsHash = _generateCredentialsHash(username, password);
      await _secureStorage.write(
        key: _credentialsHashKey,
        value: credentialsHash,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Retrieve stored username
  Future<String?> getUsername() async {
    try {
      return await _secureStorage.read(key: _usernameKey);
    } catch (e) {
      return null;
    }
  }

  /// Retrieve stored password
  Future<String?> getPassword() async {
    try {
      return await _secureStorage.read(key: _passwordKey);
    } catch (e) {
      return null;
    }
  }

  /// Retrieve both username and password
  Future<Map<String, String?>> getCredentials() async {
    try {
      final username = await getUsername();
      final password = await getPassword();

      print(
        '🔍 SecureCredentialsService.getCredentials: username=${username?.isNotEmpty == true ? "***" : "empty"}, password=${password?.isNotEmpty == true ? "***" : "empty"}',
      );

      return {'username': username, 'password': password};
    } catch (e) {
      print('🔍 SecureCredentialsService.getCredentials error: $e');
      return {'username': null, 'password': null};
    }
  }

  /// Check if credentials exist
  Future<bool> hasCredentials() async {
    try {
      final username = await getUsername();
      final password = await getPassword();
      final hasCreds =
          username != null &&
          password != null &&
          username.isNotEmpty &&
          password.isNotEmpty;
      print(
        '🔍 SecureCredentialsService.hasCredentials: username=${username?.isNotEmpty == true ? "***" : "empty"}, password=${password?.isNotEmpty == true ? "***" : "empty"}, result=$hasCreds',
      );
      return hasCreds;
    } catch (e) {
      print('🔍 SecureCredentialsService.hasCredentials error: $e');
      return false;
    }
  }

  /// Validate stored credentials
  Future<bool> validateCredentials(String username, String password) async {
    try {
      final storedHash = await _secureStorage.read(key: _credentialsHashKey);
      if (storedHash == null) return false;

      final currentHash = _generateCredentialsHash(username, password);
      return storedHash == currentHash;
    } catch (e) {
      return false;
    }
  }

  /// Clear stored credentials
  Future<void> clearCredentials() async {
    try {
      await _secureStorage.delete(key: _usernameKey);
      await _secureStorage.delete(key: _passwordKey);
      await _secureStorage.delete(key: _credentialsHashKey);
    } catch (e) {
      rethrow;
    }
  }

  /// Update stored credentials
  Future<void> updateCredentials(String username, String password) async {
    try {
      await storeCredentials(username, password);
    } catch (e) {
      rethrow;
    }
  }

  /// Generate hash for credentials validation
  String _generateCredentialsHash(String username, String password) {
    final combined = '$username:$password';
    final bytes = utf8.encode(combined);
    final hash = base64.encode(bytes);
    return hash;
  }

  /// Check if credentials are valid for VPN connection
  Future<bool> areCredentialsValid() async {
    try {
      final credentials = await getCredentials();
      final username = credentials['username'];
      final password = credentials['password'];

      return username != null &&
          password != null &&
          username.isNotEmpty &&
          password.isNotEmpty;
    } catch (e) {
      return false;
    }
  }
}

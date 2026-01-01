import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// OpenVPN Configuration Loader
/// 
/// This class provides functionality to download and validate OpenVPN
/// configuration files from URLs, similar to IVPN's ConfigLoader.
/// 
/// Features:
/// - Multiple download methods with fallback
/// - Authentication token support
/// - JSON-wrapped config unwrapping
/// - Comprehensive validation
/// - Timeout handling
class OpenVPNConfigLoader {
  static const String _browserUA =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Mobile Safari/537.36';
  static const Duration _timeout = Duration(seconds: 10);

  /// Load OpenVPN configuration from URL
  /// 
  /// Returns the configuration content as a String if successful.
  /// Throws an Exception if download or validation fails.
  static Future<String> load(String address) async {
    if (address.isEmpty) {
      throw Exception('Config address cannot be empty');
    }

    // Execute download in a separate isolate-like manner using Future
    return await _downloadConfig(address);
  }

  /// Download configuration from URL with multiple fallback methods
  static Future<String> _downloadConfig(String url) async {
    print('📥 [ConfigLoader] Downloading OpenVPN config from: $url');

    // Get authentication token if available
    final headers = await _prepareHeaders();

    // Try multiple download methods
    String? config;

    // Method 1: Standard HTTP GET
    config = await _tryMethod1(url, headers);
    if (config != null) return config;

    // Method 2: Streamed download
    config = await _tryMethod2(url, headers);
    if (config != null) return config;

    // Method 3: Direct HttpClient
    config = await _tryMethod3(url, headers);
    if (config != null) return config;

    throw Exception(
      'Failed to download valid OpenVPN config from all available methods',
    );
  }

  /// Prepare HTTP headers with authentication
  static Future<Map<String, String>> _prepareHeaders() async {
    final headers = {
      'User-Agent': _browserUA,
      'Accept': '*/*',
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('session_token') ?? 
                    prefs.getString('session_token_fallback') ??
                    prefs.getString('token');
      
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
        headers['session'] = token;
        print('🔑 [ConfigLoader] Added authentication tokens to request');
      }
    } catch (e) {
      print('⚠️ [ConfigLoader] Could not get token: $e');
    }

    return headers;
  }

  /// Method 1: Standard http.get
  static Future<String?> _tryMethod1(
    String url,
    Map<String, String> headers,
  ) async {
    try {
      print('🚀 [ConfigLoader] Method 1: Standard HTTP GET');
      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      print('📡 [ConfigLoader] Method 1 Status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        String content = response.body;
        print('📄 [ConfigLoader] Method 1 Body Length: ${content.length}');

        content = _unwrapJsonConfig(content);

        if (_isValidOpenVPNConfig(content)) {
          print('✅ [ConfigLoader] Method 1 successful');
          return content;
        }
        print('⚠️ [ConfigLoader] Method 1: Content validation failed');
      }
    } catch (e) {
      print('⚠️ [ConfigLoader] Method 1 Exception: $e');
    }
    return null;
  }

  /// Method 2: Streamed download with http.Client
  static Future<String?> _tryMethod2(
    String url,
    Map<String, String> headers,
  ) async {
    try {
      print('🚀 [ConfigLoader] Method 2: Streamed download');
      final client = http.Client();
      final request = http.Request('GET', Uri.parse(url));
      request.headers.addAll(headers);
      request.followRedirects = true;

      final streamedResponse =
          await client.send(request).timeout(_timeout);

      print('📡 [ConfigLoader] Method 2 Status: ${streamedResponse.statusCode}');
      
      if (streamedResponse.statusCode == 200) {
        final responseBody = await streamedResponse.stream.bytesToString();
        String content = _unwrapJsonConfig(responseBody);

        if (_isValidOpenVPNConfig(content)) {
          print('✅ [ConfigLoader] Method 2 successful');
          client.close();
          return content;
        }
        print('⚠️ [ConfigLoader] Method 2: Content validation failed');
      }
      client.close();
    } catch (e) {
      print('⚠️ [ConfigLoader] Method 2 Exception: $e');
    }
    return null;
  }

  /// Method 3: Direct HttpClient (similar to Java URLConnection)
  static Future<String?> _tryMethod3(
    String url,
    Map<String, String> headers,
  ) async {
    try {
      print('🚀 [ConfigLoader] Method 3: Direct HttpClient');
      final httpClient = HttpClient();
      httpClient.connectionTimeout = _timeout;
      
      final request = await httpClient.getUrl(Uri.parse(url));
      
      // Add headers
      headers.forEach((key, value) {
        request.headers.set(key, value);
      });

      final response = await request.close();
      print('📡 [ConfigLoader] Method 3 Status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final content = await response.transform(utf8.decoder).join();
        String unwrapped = _unwrapJsonConfig(content);

        if (_isValidOpenVPNConfig(unwrapped)) {
          print('✅ [ConfigLoader] Method 3 successful');
          httpClient.close();
          return unwrapped;
        }
        print('⚠️ [ConfigLoader] Method 3: Content validation failed');
      }
      httpClient.close();
    } catch (e) {
      print('⚠️ [ConfigLoader] Method 3 Exception: $e');
    }
    return null;
  }

  /// Unwrap JSON-encoded configuration
  /// 
  /// Some APIs return configs wrapped in JSON like:
  /// {"config": "client\ndev tun\n..."}
  static String _unwrapJsonConfig(String content) {
    if (content.trim().startsWith('{') && content.trim().endsWith('}')) {
      try {
        final decoded = json.decode(content);
        if (decoded is Map<String, dynamic>) {
          // Try common JSON keys
          if (decoded.containsKey('config')) {
            return decoded['config'].toString();
          }
          if (decoded.containsKey('content')) {
            return decoded['content'].toString();
          }
          if (decoded.containsKey('file')) {
            return decoded['file'].toString();
          }
          if (decoded.containsKey('data')) {
            return decoded['data'].toString();
          }
          if (decoded.containsKey('ovpn')) {
            return decoded['ovpn'].toString();
          }
        }
      } catch (e) {
        print('⚠️ [ConfigLoader] Failed to decode JSON: $e');
      }
    }
    return content;
  }

  /// Validate OpenVPN configuration content
  /// 
  /// Checks for:
  /// - Required OpenVPN directives (client, remote, dev, proto)
  /// - Certificate tags (<ca>, <cert>, <key>, etc.)
  /// - Absence of HTML content
  /// - Absence of error messages
  static bool _isValidOpenVPNConfig(String content) {
    if (content.trim().isEmpty) {
      print('❌ [ConfigLoader] Config is empty');
      return false;
    }

    final sanitized = content.trim();
    final lowerContent = sanitized.toLowerCase();

    // Check for HTML content (common error response)
    if (lowerContent.contains('<html') ||
        lowerContent.contains('<!doctype') ||
        lowerContent.contains('<body') ||
        lowerContent.contains('<head')) {
      print('❌ [ConfigLoader] Content appears to be HTML');
      return false;
    }

    // Check for error messages
    if (lowerContent.contains('error') &&
        (lowerContent.contains('not found') ||
            lowerContent.contains('forbidden') ||
            lowerContent.contains('unauthorized'))) {
      print('❌ [ConfigLoader] Content appears to be an error message');
      return false;
    }

    // Check for OpenVPN certificate tags
    final hasTags = content.contains('<ca>') ||
        content.contains('<cert>') ||
        content.contains('<key>') ||
        content.contains('<tls-auth>') ||
        content.contains('-----BEGIN CERTIFICATE-----');

    // Check for OpenVPN directives
    final lines = sanitized.split('\n');
    bool hasClient = false;
    bool hasRemote = false;
    bool hasDev = false;
    bool hasProto = false;

    // Scan first 50 lines for directives
    for (final line in lines.take(50)) {
      final trimmed = line.trim().toLowerCase();
      if (trimmed.isEmpty ||
          trimmed.startsWith('#') ||
          trimmed.startsWith(';')) {
        continue;
      }

      if (trimmed.startsWith('client')) hasClient = true;
      if (trimmed.startsWith('remote ')) hasRemote = true;
      if (trimmed.startsWith('dev ')) hasDev = true;
      if (trimmed.startsWith('proto ')) hasProto = true;
    }

    // Valid config should have tags OR (client + at least one other directive)
    final isValid = hasTags || (hasClient && (hasRemote || hasDev || hasProto));

    if (!isValid) {
      print(
        '❌ [ConfigLoader] Validation failed: tags=$hasTags, client=$hasClient, remote=$hasRemote, dev=$hasDev, proto=$hasProto',
      );
      final preview = sanitized.length > 200
          ? sanitized.substring(0, 200)
          : sanitized;
      print('   Preview: $preview');
    }

    return isValid;
  }

  /// Parse configuration content (for future use)
  /// 
  /// This can be extended to parse the config into a structured object
  /// similar to IVPN's ConfigParser.convertProfile()
  static Map<String, dynamic> parseConfig(String content) {
    final config = <String, dynamic>{};
    final lines = content.split('\n');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      final parts = trimmed.split(' ');
      if (parts.isEmpty) continue;

      final directive = parts[0].toLowerCase();
      final value = parts.length > 1 ? parts.sublist(1).join(' ') : '';

      config[directive] = value;
    }

    return config;
  }
}

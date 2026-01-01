import 'dart:convert';
import '../core/constants/api_endpoints.dart';

enum Environment { cloudios, ibsng, swr, custom }

class EnvironmentConfig {
  static Environment _currentEnvironment = Environment.cloudios;

  static Environment get currentEnvironment => _currentEnvironment;

  static void setEnvironment(Environment environment) {
    _currentEnvironment = environment;
  }

  static String get baseUrl {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // Bahar/CloudIOS backend base URL
        return 'https://clu.gsmvapp.com';
      case Environment.ibsng:
        return 'https://api.ibsng.com/v2';
      case Environment.swr:
        return ApiEndpoints.baseUrl;
      case Environment.custom:
        return 'https://your-custom-api.com/v1';
    }
  }

  static String get apiKey {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return 'cloudios_api_key_here';
      case Environment.ibsng:
        return 'ibsng_api_key_here';
      case Environment.swr:
        return ApiEndpoints.apiKey;
      case Environment.custom:
        return 'custom_api_key_here';
    }
  }

  static Map<String, String> get headers {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return {
          'Content-Type': 'application/json',
          // Authorization for CloudIOS is typically a raw token header on subsequent calls.
          // Per-call overrides can set 'authorization'.
          'X-Platform': 'android',
          'X-App-Version': '1.0.0',
        };
      case Environment.ibsng:
        return {
          'Content-Type': 'application/json',
          'X-API-Key': apiKey,
          'X-Client': 'megaVPN',
          'Accept': 'application/json',
        };
      case Environment.swr:
        return {
          'Content-Type': 'application/json',
          'Authorization': 'Basic ${_encodeApiKey(apiKey)}',
          'X-Environment': 'production',
        };
      case Environment.custom:
        return {
          'Content-Type': 'application/json',
          'X-Custom-Key': apiKey,
          'X-App-ID': 'megavpn_custom',
        };
    }
  }

  static String _encodeApiKey(String apiKey) {
    // Base64 encoding for Basic auth
    return base64Encode(utf8.encode(apiKey));
  }

  static int get timeoutSeconds {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return 30;
      case Environment.ibsng:
        return 45;
      case Environment.swr:
        return 25;
      case Environment.custom:
        return 60;
    }
  }

  static bool get enableLogging {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return true;
      case Environment.ibsng:
        return false;
      case Environment.swr:
        return true;
      case Environment.custom:
        return true;
    }
  }

  static String get environmentName {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return 'CloudIOS';
      case Environment.ibsng:
        return 'IBSng';
      case Environment.swr:
        return 'SWR';
      case Environment.custom:
        return 'Custom';
    }
  }

  static String get environmentColor {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return '#2196F3'; // Blue
      case Environment.ibsng:
        return '#4CAF50'; // Green
      case Environment.swr:
        return '#FF9800'; // Orange
      case Environment.custom:
        return '#9C27B0'; // Purple
    }
  }

  // Feature flags for different environments
  static bool get showCountriesFeature {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return false; // Hide countries feature for cloudios
      case Environment.ibsng:
        return true;
      case Environment.swr:
        return true;
      case Environment.custom:
        return true;
    }
  }

  static bool get showVirtualTravelFeature {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return false; // Hide virtual travel feature for cloudios
      case Environment.ibsng:
        return true;
      case Environment.swr:
        return true;
      case Environment.custom:
        return true;
    }
  }

  static bool get showQRCodeFeature {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        return false; // Hide QR code feature for cloudios
      case Environment.ibsng:
        return true;
      case Environment.swr:
        return true;
      case Environment.custom:
        return true;
    }
  }

  // API Endpoints for different environments
  static String get authEndpoint {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // VPNService.Login -> POST User/Login?Type=User
        return '$baseUrl/User/Login?Type=User';
      case Environment.ibsng:
        return '$baseUrl/user/login';
      case Environment.swr:
        return '$baseUrl/authentication';
      case Environment.custom:
        return '$baseUrl/login';
    }
  }

  static String get vpnServersEndpoint {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // VPNService.getAllServers -> POST Smart/Fetch?Type=User
        return '$baseUrl/Smart/Fetch?Type=User';
      case Environment.ibsng:
        return '$baseUrl/servers';
      case Environment.swr:
        return '$baseUrl/vpn/servers';
      case Environment.custom:
        return '$baseUrl/servers';
    }
  }

  static String get userProfileEndpoint {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // Using AdminProfile as a general settings/profile endpoint
        return '$baseUrl/Smart/AdminProfile?Type=User';
      case Environment.ibsng:
        return '$baseUrl/profile';
      case Environment.swr:
        return '$baseUrl/user';
      case Environment.custom:
        return '$baseUrl/profile';
    }
  }

  static String get subscriptionEndpoint {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // Placeholder; CloudIOS/Bahar may not use this exact endpoint
        return '$baseUrl/AccountRequest?Type=User';
      case Environment.ibsng:
        return '$baseUrl/plans';
      case Environment.swr:
        return '$baseUrl/subscription';
      case Environment.custom:
        return '$baseUrl/plans';
    }
  }

  static String get qrCodeEndpoint {
    switch (_currentEnvironment) {
      case Environment.cloudios:
        // Not available; keep placeholder path to avoid calls
        return '$baseUrl/qr/generate';
      case Environment.ibsng:
        return '$baseUrl/qr/create';
      case Environment.swr:
        return '$baseUrl/qr';
      case Environment.custom:
        return '$baseUrl/qr';
    }
  }
}

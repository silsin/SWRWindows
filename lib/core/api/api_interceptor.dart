import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_endpoints.dart';

/// Interceptor to automatically add session token to headers
class ApiInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;

  ApiInterceptor(this._storage);

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      // 1. Get session token with fallback
      String? sessionToken = await _storage.read(key: 'session_token');
      bool usedFallback = false;
      
      if (sessionToken == null || sessionToken.isEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          sessionToken = prefs.getString('session_token_fallback');
          if (sessionToken != null && sessionToken.isNotEmpty) {
            usedFallback = true;
          }
        } catch (_) {}
      }

      // 2. Add session header
      if (sessionToken != null && sessionToken.isNotEmpty) {
        options.headers['session'] = sessionToken;
        final source = usedFallback ? 'FALLBACK' : 'SECURE';
        print('🔐 [$source] Attached session header: ${sessionToken.substring(0, min(10, sessionToken.length))}...');
      } else {
        print('⚠️ No session token found for request to: ${options.path}');
      }

      // 3. Add API Key (token) to request body for POST/PUT
      // CRITICAL: Do not overwrite if 'token' is already present (might be a session token)
      const String apiKeyParam = 'token';
      final String apiKeyValue = ApiEndpoints.apiKey;

      if (options.method == 'GET' || options.method == 'DELETE') {
        options.queryParameters ??= {};
        if (options.queryParameters![apiKeyParam] == null) {
          options.queryParameters![apiKeyParam] = apiKeyValue;
        }
      } else {
        if (options.data is Map) {
          if (options.data[apiKeyParam] == null || options.data[apiKeyParam].toString().isEmpty) {
            options.data[apiKeyParam] = apiKeyValue;
          }
        } else if (options.data == null) {
          options.data = {apiKeyParam: apiKeyValue};
        } else if (options.data is FormData) {
          final hasToken = options.data.fields.any((f) => f.key == apiKeyParam);
          if (!hasToken) {
            options.data.fields.add(MapEntry(apiKeyParam, apiKeyValue));
          }
        }
      }

      // 4. Set Content-Type
      if (options.data is Map || options.data == null) {
        options.headers['Content-Type'] = 'application/json';
      }

      // Enhanced request logging
      print('📡 [API REQUEST] ${options.method} ${options.path}');
      print('   ├─ Headers:');
      if (options.headers.containsKey('session')) {
        final token = options.headers['session'].toString();
        print('   │  └─ session (JWT): ${token.substring(0, min(20, token.length))}...');
      } else {
        print('   │  └─ session (JWT): NOT PRESENT ⚠️');
      }
      print('   └─ Body/Query:');
      if (options.method == 'GET' || options.method == 'DELETE') {
        if (options.queryParameters?.containsKey('token') == true) {
          final apiKey = options.queryParameters!['token'].toString();
          print('      └─ token (API Key): ${apiKey.substring(0, min(15, apiKey.length))}...');
        }
      } else {
        if (options.data is Map && options.data['token'] != null) {
          final apiKey = options.data['token'].toString();
          print('      └─ token (API Key): ${apiKey.substring(0, min(15, apiKey.length))}...');
        }
      }

      handler.next(options);
    } catch (e) {
      print('❌ Error in ApiInterceptor: $e');
      handler.next(options);
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    print('📊 [RES] ${response.statusCode} for ${response.requestOptions.path}');
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    print('❌ [ERR] ${err.response?.statusCode ?? "N/A"} for ${err.requestOptions.path}: ${err.message}');
    if (err.response?.data != null) {
      print('📄 Response Data: ${err.response?.data}');
    }
    super.onError(err, handler);
  }
}

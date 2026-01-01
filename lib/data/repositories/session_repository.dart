import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/models/session/session_new_request.dart';
import '../../core/models/session/session_new_response.dart';
import '../services/ivpn_api_service.dart';

/// Repository for handling session and authentication
class SessionRepository {
  final IvpnApiService _apiService;
  final FlutterSecureStorage _storage;

  SessionRepository(this._apiService, this._storage);

  SessionNewResponse _withSessionToken(
    SessionNewResponse response,
    String sessionToken,
  ) {
    if (response.session.isNotEmpty) return response;
    return SessionNewResponse(
      success: response.success,
      code: response.code,
      account: response.account,
      session: sessionToken,
      refresh: response.refresh,
      deviceId: response.deviceId,
      countDevice: response.countDevice,
      activeDevices: response.activeDevices,
      clientIp: response.clientIp,
    );
  }

  /// Login with username and password
  Future<SessionNewResponse> login({
    required String username,
    required String password,
    required String deviceId,
    bool force = false,
  }) async {
    final request = SessionNewRequest(
      username: username,
      password: password,
      deviceId: deviceId,
      os: 'Android',
      version: '1.0.0', // Should be dynamic
    );

    if (force) {
      try {
        await _apiService.deleteAllSessions(deviceId: deviceId);
      } catch (_) {
        // Match Kotlin behavior: if force logout fails, continue with login attempt.
      }
    }

    final response = await _apiService.newSession(request);

    // Match Kotlin check: if too many devices are active, treat as login failure.
    final account = response.account;
    final tooManyDevices =
        account != null &&
        response.countDevice > account.count &&
        response.activeDevices.isNotEmpty;

    if (tooManyDevices) {
      await _clearStoredSessionTokens();
      throw Exception('SESSION_TOO_MANY');
    }

    if (response.success) {
      final token = response.session.isNotEmpty ? response.session : response.toJson()['session_token']?.toString() ?? '';
       await _storage.write(key: 'session_token', value: token);
      await _storage.write(key: 'refresh_token', value: response.refresh);
      
      // Also save to SharedPreferences as a fallback for some platforms
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('session_token_fallback', token);
       } catch (e) {
       }
    } else {
      print('❌ Login failed in repository: ${response.code}');
    }

    return response;
  }

  Future<void> _clearStoredSessionTokens() async {
    await _storage.delete(key: 'session_token');
    await _storage.delete(key: 'refresh_token');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('session_token_fallback');
    } catch (_) {}
  }

  /// Logout current session
  Future<void> logout() async {
    final sessionToken = await _storage.read(key: 'session_token');
    if (sessionToken != null) {
      try {
        await _apiService.deleteSession(sessionToken);
      } catch (e) {
        // Ignore logout errors
      }
      await _storage.delete(key: 'session_token');
      await _storage.delete(key: 'refresh_token');
    }
  }

  /// Restore session from storage
  Future<SessionNewResponse?> restoreSession() async {
    print('🔍 Attempting to restore session...');
    String? sessionToken = await _storage.read(key: 'session_token');
    
    if (sessionToken == null || sessionToken.isEmpty) {
      print('⚠️ No session token found in SecureStorage, checking fallback...');
      try {
        final prefs = await SharedPreferences.getInstance();
        sessionToken = prefs.getString('session_token_fallback');
      } catch (e) {
        print('⚠️ Failed to read fallback token: $e');
      }
    }

    if (sessionToken == null || sessionToken.isEmpty) {
      print('❌ No session token found in any storage');
      return null;
    }

    print('🎫 Found session token: ${sessionToken.substring(0, sessionToken.length > 10 ? 10 : sessionToken.length)}...');

    try {
      print('📡 Checking session status with server...');
      final response = await _apiService.sessionStatus(sessionToken);
      print('📊 Session status response: success=${response.success}, code=${response.code}');

      // Kotlin: if response is not success OR certain codes indicate logged out, clear local session.
      const invalidCodes = {7, 8};

      if (!response.success || invalidCodes.contains(response.code)) {
        print('❌ Session is invalid according to server');
        await _clearStoredSessionTokens();
        return null;
      }
      
      return _withSessionToken(response, sessionToken);
    } catch (e) {
      print('⚠️ Error checking session status: $e');
      // If it's a network error, we might want to return a "potentially valid" session
      // instead of forcing login, but we need account info.
      // For now, if we have a token, let's try to proceed if the error is a timeout or network error.
      if (e.toString().contains('Timeout') || e.toString().contains('Network')) {
        print('🌐 Network error detected, trying to proceed with cached token');
        return SessionNewResponse(
          success: true,
          code: 200,
          session: sessionToken,
          refresh: '',
          deviceId: '',
          countDevice: 0,
          activeDevices: [],
          clientIp: '',
        );
      }
      return null;
    }
  }

  /// Get current session token
  Future<String?> getSessionToken() async {
    return await _storage.read(key: 'session_token');
  }
}

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/models/session/session_account_info.dart';
import '../services/ivpn_api_service.dart';

/// Repository for account management
class AccountRepository {
  final IvpnApiService _apiService;
  final String _apiKey;
  final FlutterSecureStorage _storage;

  AccountRepository(this._apiService, this._apiKey, this._storage);

  /// Get user traffic and account info
  Future<SessionAccountInfo> getTrafficInfo() async {
    return await _apiService.getUserTraffic();
  }

  /// Change password
  Future<void> changePassword(String oldPassword, String newPassword) async {
    final token = await _storage.read(key: 'session_token');
    if (token == null) throw Exception('Not authenticated');

    await _apiService.changePassword(
      sessionToken: token,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  /// Delete account
  Future<void> deleteAccount() async {
    final token = await _storage.read(key: 'session_token');
    if (token == null) throw Exception('Not authenticated');

    await _apiService.deleteAccount(token);
    await _storage.delete(key: 'session_token');
    await _storage.delete(key: 'refresh_token');
  }

  /// Set push ID
  Future<void> updatePushId(String pushId) async {
    final token = await _storage.read(key: 'session_token');
    if (token != null) {
      await _apiService.setPushId(token: token, pushId: pushId);
    }
  }
}

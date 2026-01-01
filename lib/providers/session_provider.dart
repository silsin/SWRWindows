import 'package:flutter/foundation.dart';
import '../data/repositories/session_repository.dart';
import '../core/models/session/session_new_response.dart';
import '../core/models/account/account.dart';
import '../core/api/api_exception.dart';

class SessionProvider extends ChangeNotifier {
  final SessionRepository _repository;

  SessionNewResponse? _session;
  bool _isLoading = false;
  String? _error;

  SessionProvider(this._repository);

  // Getters
  bool get isAuthenticated => _session != null && _session!.success;
  bool get isLoading => _isLoading;
  String? get error => _error;
  Account? get account => _session?.account;
  String? get sessionToken => _session?.session;

  Future<void> login(String username, String password, {String? deviceId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final finalDeviceId = deviceId ?? 'android_unknown_device';
      _session = await _repository.login(
        username: username,
        password: password,
        deviceId: finalDeviceId,
      );
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
      _session = null;
    } catch (e) {
      _error = 'Unexpected error occurred';
      _session = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _repository.logout();
      _session = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> checkSession() async {
    final session = await _repository.restoreSession();
    if (session == null) {
      _session = null;
      _isLoading = false;
      notifyListeners();
    } else {
      _session = session;
      _isLoading = false;
      notifyListeners();
    }
  }
}

import 'package:flutter/foundation.dart';
import '../data/repositories/account_repository.dart';
import '../core/models/session/session_account_info.dart';
import '../core/api/api_exception.dart';

class AccountProvider extends ChangeNotifier {
  final AccountRepository _repository;

  SessionAccountInfo? _accountInfo;
  bool _isLoading = false;
  String? _error;

  AccountProvider(this._repository);

  SessionAccountInfo? get accountInfo => _accountInfo;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadAccountInfo() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _accountInfo = await _repository.getTrafficInfo();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Failed to load account info';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> changePassword(String oldPassword, String newPassword) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.changePassword(oldPassword, newPassword);
    } on ApiException catch (e) {
      _error = e.message;
      rethrow; // Let UI handle success/fail message
    } catch (e) {
      _error = 'Failed to change password';
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/models/server/protocol.dart';

class ProtocolProvider extends ChangeNotifier {
  Protocol _selectedProtocol = Protocol.openvpn;

  Protocol get selectedProtocol => _selectedProtocol;

  ProtocolProvider() {
    _loadDefaultProtocol();
  }

  Future<void> _loadDefaultProtocol() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedProtocol = prefs.getString('selected_protocol');
      if (savedProtocol != null && savedProtocol.isNotEmpty) {
        _selectedProtocol = Protocol.fromString(savedProtocol);
      } else {
        // Set default protocol for first time users
        _selectedProtocol = Protocol.openvpn;
        await prefs.setString('selected_protocol', _selectedProtocol.toString());
      }
      notifyListeners();
    } catch (e) {
      _selectedProtocol = Protocol.openvpn;
      notifyListeners();
    }
  }

  Future<void> setProtocol(Protocol protocol) async {
    _selectedProtocol = protocol;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_protocol', protocol.toString());
    } catch (e) {
      // Ignore errors
    }
  }
}

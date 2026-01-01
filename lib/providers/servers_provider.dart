import 'package:flutter/foundation.dart';
import '../data/repositories/servers_repository.dart';
import '../core/models/server/server.dart';
import '../core/models/server/protocol.dart';
import '../core/api/api_exception.dart';

class ServersProvider extends ChangeNotifier {
  final ServersRepository _repository;

  List<Server> _allServers = [];
  List<Server> _filteredServers = [];
  bool _isLoading = false;
  String? _error;
  
  // Filters
  Protocol? _selectedProtocol;
  String _searchQuery = '';

  ServersProvider(this._repository);

  // Getters
  List<Server> get servers => _filteredServers;
  List<Server> get allServers => _allServers;
  bool get isLoading => _isLoading;
  String? get error => _error;
  Protocol? get selectedProtocol => _selectedProtocol;

  Future<void> loadServers() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _allServers = await _repository.getServers();
      _applyFilters();
    } on ApiException catch (e) {
      print('Servers Provider: API Error loading servers: ${e.message}');
      _error = e.message;
    } catch (e) {
      print('Servers Provider: Error loading servers: $e');
      _error = 'Failed to load servers';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setProtocolFilter(Protocol? protocol) {
    _selectedProtocol = protocol;
    _applyFilters();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filteredServers = _allServers.where((server) {
      bool matchesProtocol = _selectedProtocol == null || server.type == _selectedProtocol;
      bool matchesSearch = _searchQuery.isEmpty || 
          server.hostname.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          server.country.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          server.city.toLowerCase().contains(_searchQuery.toLowerCase());
          
      return matchesProtocol && matchesSearch;
    }).toList();
  }

  Future<void> rateServer(Server server, int rating) async {
    try {
      await _repository.rateServer(server.id, rating);
    } catch (e) {
      // Silently fail or show snackbar in UI
      print('Failed to rate server: $e');
    }
  }
}

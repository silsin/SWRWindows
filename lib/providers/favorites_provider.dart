import 'package:flutter/foundation.dart';
import '../data/repositories/favorites_repository.dart';
import '../data/repositories/servers_repository.dart'; // Need this to fetch favorite server details
import '../core/models/server/server.dart';
import '../core/api/api_exception.dart';

class FavoritesProvider extends ChangeNotifier {
  final FavoritesRepository _favoritesRepository;
  final ServersRepository _serversRepository;

  List<Server> _favorites = [];
  bool _isLoading = false;
  String? _error;

  FavoritesProvider(this._favoritesRepository, this._serversRepository);

  List<Server> get favorites => _favorites;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadFavorites() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _favorites = await _serversRepository.getFavoriteServers();
      print('Favorites Provider: Fetched ${_favorites.length} favorite servers.');
      for (var server in _favorites) {
        print('Favorite Server: ID=${server.id}, Host=${server.hostname}, Country=${server.country}, Type=${server.type}');
      }
    } on ApiException catch (e) {
      print('Favorites Provider: API Error loading favorites: ${e.message}');
      _error = e.message;
    } catch (e) {
      print('Favorites Provider: Error loading favorites: $e');
      _error = 'Failed to load favorites';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addFavorite(Server server) async {
    try {
      await _favoritesRepository.addFavorite(server.id);
      // Optimistically update list or reload
      await loadFavorites();
    } catch (e) {
      _error = 'Failed to add favorite';
      notifyListeners();
    }
  }

  Future<void> removeFavorite(Server server) async {
    try {
      await _favoritesRepository.removeFavorite(server.id);
      // Optimistically update list or reload
      await loadFavorites();
    } catch (e) {
      _error = 'Failed to remove favorite';
      notifyListeners();
    }
  }

  bool isFavorite(String serverId) {
    return _favorites.any((s) => s.id == serverId);
  }
}

import '../server/server.dart';
import '../server/servers_list_response.dart';

/// Response containing favorite servers
class FavoriteListResponse {
  final bool success;
  final ServerLists favorites;

  FavoriteListResponse({
    required this.success,
    required this.favorites,
  });

  factory FavoriteListResponse.fromJson(Map<String, dynamic> json) {
    return FavoriteListResponse(
      success: json['success'] ?? false,
      favorites: ServerLists.fromJson(json['favorites'] ?? {}),
    );
  }
}

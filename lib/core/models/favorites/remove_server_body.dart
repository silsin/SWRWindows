/// Request body to remove a server from favorites
class RemoveServerBody {
  final String serverId;
  final String token;

  RemoveServerBody({
    required this.serverId,
    required this.token,
  });

  Map<String, dynamic> toJson() {
    return {
      'server_id': serverId,
      'token': token,
    };
  }
}

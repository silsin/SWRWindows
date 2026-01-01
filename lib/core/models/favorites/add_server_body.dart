/// Request body to add a server to favorites
class AddServerBody {
  final String serverId;
  final String token;

  AddServerBody({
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

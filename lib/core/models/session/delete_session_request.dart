/// Request to delete session (Logout or Delete Account)
class DeleteSessionRequest {
  final String sessionToken;

  DeleteSessionRequest({required this.sessionToken});

  Map<String, dynamic> toJson() {
    return {
      'token': sessionToken,
    };
  }
}

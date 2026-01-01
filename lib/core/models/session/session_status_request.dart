/// Request to get session status
class SessionStatusRequest {
  final String sessionToken;

  SessionStatusRequest({required this.sessionToken});

  Map<String, dynamic> toJson() {
    return {
      'token': sessionToken,
    };
  }
}

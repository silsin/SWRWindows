/// Request body for creating a new session (Login)
class SessionNewRequest {
  final String username;
  final String password;
  final String? token;
  final String deviceId;
  final String os;
  final String version;

  SessionNewRequest({
    required this.username,
    required this.password,
    this.token,
    required this.deviceId,
    this.os = 'Android',
    required this.version,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'username': username,
      'password': password,
      'deviceid': deviceId,
      'os': os,
      'version': version,
    };

    if (token != null) {
      data['token'] = token;
    }

    return data;
  }
}

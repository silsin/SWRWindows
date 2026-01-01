import '../account/account.dart';

/// Response for new session request (Login)
class SessionNewResponse {
  final bool success;
  final int code;
  final Account? account;
  final String session;
  final String refresh;
  final String deviceId;
  final int countDevice;
  final List<ActiveDevice> activeDevices;
  final String clientIp;

  SessionNewResponse({
    required this.success,
    required this.code,
    this.account,
    required this.session,
    required this.refresh,
    required this.deviceId,
    required this.countDevice,
    required this.activeDevices,
    required this.clientIp,
  });

  factory SessionNewResponse.fromJson(Map<String, dynamic> json) {
    return SessionNewResponse(
      success: json['success'] ?? false,
      code: json['code'] ?? 0,
      account:
          json['account'] != null ? Account.fromJson(json['account']) : null,
      session: json['session'] ?? json['session_token'] ?? '',
      refresh: json['refresh'] ?? '',
      deviceId: json['deviceid'] ?? '',
      countDevice: json['countdevice'] ?? 0,
      activeDevices: (json['activedevice'] as List?)
              ?.map((e) => ActiveDevice.fromJson(e))
              .toList() ??
          [],
      clientIp: json['clientip'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'code': code,
      'account': account?.toJson(),
      'session': session,
      'refresh': refresh,
      'deviceid': deviceId,
      'countdevice': countDevice,
      'activedevice': activeDevices.map((e) => e.toJson()).toList(),
      'clientip': clientIp,
    };
  }
}

/// Represents an active device in the session
class ActiveDevice {
  final String id;
  final String name;
  final String lastLogin;

  ActiveDevice({
    required this.id,
    required this.name,
    required this.lastLogin,
  });

  factory ActiveDevice.fromJson(Map<String, dynamic> json) {
    return ActiveDevice(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      lastLogin: json['last_login'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'last_login': lastLogin,
    };
  }
}

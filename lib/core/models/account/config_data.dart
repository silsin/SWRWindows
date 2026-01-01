/// Extra configuration data for account
class ConfigData {
  final bool ads;
  final int connectedDevices;
  final String limitDevice;
  final String limitUser;

  ConfigData({
    required this.ads,
    required this.connectedDevices,
    required this.limitDevice,
    required this.limitUser,
  });

  factory ConfigData.fromJson(Map<String, dynamic> json) {
    return ConfigData(
      ads: json['ads'] ?? false,
      connectedDevices: json['connected_devices'] ?? 0,
      limitDevice: json['limit_device'] ?? '0',
      limitUser: json['limit_user'] ?? '0',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ads': ads,
      'connected_devices': connectedDevices,
      'limit_device': limitDevice,
      'limit_user': limitUser,
    };
  }
}

// ignore_for_file: non_constant_identifier_names

import 'access_protocol.dart';
import 'time.dart';
import 'config_data.dart';

/// Full account model
class Account {
  final AccessProtocol accessProtocol;
  final String autoRenew;
  final int count;
  final String name;
  final String password;
  final String port;
  final bool staticIp;
  final String status;
  final Time time;
  final String traffic;
  final String username;
  final ConfigData config;
  final dynamic lastConnection;

  Account({
    required this.accessProtocol,
    required this.autoRenew,
    required this.count,
    required this.name,
    required this.password,
    required this.port,
    required this.staticIp,
    required this.status,
    required this.time,
    required this.traffic,
    required this.username,
    required this.config,
    this.lastConnection,
  });

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      accessProtocol:
          AccessProtocol.fromJson(json['accessprotocol'] ?? {}),
      autoRenew: json['autorenew'] ?? '',
      count: json['count'] ?? 0,
      name: json['name'] ?? '',
      password: json['password'] ?? '',
      port: json['port'] ?? '',
      staticIp: json['staticip'] ?? false,
      status: json['status'] ?? '',
      time: Time.fromJson(json['time'] ?? '0'),
      traffic: json['traffic'] ?? '0',
      username: json['username'] ?? '',
      config: ConfigData.fromJson(json['config'] ?? {}),
      lastConnection: json['lastconnection'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accessprotocol': accessProtocol.toJson(),
      'autorenew': autoRenew,
      'count': count,
      'name': name,
      'password': password,
      'port': port,
      'staticip': staticIp,
      'status': status,
      'time': time.value,
      'traffic': traffic,
      'username': username,
      'config': config.toJson(),
      'lastconnection': lastConnection,
    };
  }
}

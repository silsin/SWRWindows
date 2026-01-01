import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceInfoService {
  static final DeviceInfoService _instance = DeviceInfoService._internal();
  factory DeviceInfoService() => _instance;
  DeviceInfoService._internal();

  String? _cachedId;

  Future<String> getDeviceId() async {
    if (_cachedId != null) return _cachedId!;

    try {
      final prefs = await SharedPreferences.getInstance();
      final storedId = prefs.getString('persistent_device_id');
      
      if (storedId != null && storedId.isNotEmpty) {
        _cachedId = storedId;
        return storedId;
      }

      // Create a unique device identifier once
      final platform = Platform.operatingSystem;
      final platformVersion = Platform.operatingSystemVersion;
      final localHostname = Platform.localHostname;
      final random = DateTime.now().microsecondsSinceEpoch.toString();

      // Combine platform information to create a unique hash
      final deviceString = '$platform:$platformVersion:$localHostname:$random';

      // Generate SHA256 hash of the device string
      final bytes = utf8.encode(deviceString);
      final digest = sha256.convert(bytes);

      // Return first 16 characters of the hash as device ID
      final newId = digest.toString().substring(0, 16).toUpperCase();
      
      await prefs.setString('persistent_device_id', newId);
      _cachedId = newId;
      print('📱 Generated and saved new persistent device ID: $newId');
      
      return newId;
    } catch (e) {
      debugPrint('Error generating device ID: $e');
      // Fallback to a simple ID but try to keep it stable in memory
      _cachedId ??= 'UNKNOWN_${DateTime.now().millisecondsSinceEpoch}';
      return _cachedId!;
    }
  }
}



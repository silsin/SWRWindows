import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class NotificationPermissionService {
  static final NotificationPermissionService _instance =
      NotificationPermissionService._internal();
  factory NotificationPermissionService() => _instance;
  NotificationPermissionService._internal();

  /// Check if notification permission is granted
  Future<bool> isNotificationPermissionGranted() async {
    try {
      final status = await Permission.notification.status;
      return status.isGranted;
    } catch (e) {
      print('❌ Error checking notification permission: $e');
      return false;
    }
  }

  /// Request notification permission
  Future<bool> requestNotificationPermission() async {
    try {
      final status = await Permission.notification.status;

      if (status.isGranted) {
        print('✅ Notification permission already granted');
        return true;
      }

      if (status.isDenied) {
        final result = await Permission.notification.request();

        if (result.isGranted) {
          print('✅ Notification permission granted');
          return true;
        } else if (result.isPermanentlyDenied) {
          print('⚠️ Notification permission permanently denied');
          return false;
        } else {
          print('❌ Notification permission denied');
          return false;
        }
      }

      return false;
    } catch (e) {
      print('❌ Error requesting notification permission: $e');
      return false;
    }
  }

  /// Show a dialog to guide user to settings if permission is permanently denied
  Future<void> showPermissionDeniedDialog(BuildContext context) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Notification Permission Required'),
          content: const Text(
            'To receive VPN connection notifications, please enable notification permission in your device settings.',
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text('Open Settings'),
              onPressed: () {
                Navigator.of(context).pop();
                openAppSettings();
              },
            ),
          ],
        );
      },
    );
  }

  /// Check and request permission with user-friendly dialog if needed
  Future<bool> ensureNotificationPermission(BuildContext context) async {
    final isGranted = await isNotificationPermissionGranted();

    if (isGranted) {
      return true;
    }

    final granted = await requestNotificationPermission();

    if (!granted) {
      final status = await Permission.notification.status;
      if (status.isPermanentlyDenied) {
        await showPermissionDeniedDialog(context);
      }
    }

    return granted;
  }
}

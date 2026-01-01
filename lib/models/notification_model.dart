import 'package:flutter/material.dart';

enum NotificationType { security, updates, promotions, system }

class NotificationItem {
  final String id;
  final String title;
  final String message;
  final NotificationType type;
  final DateTime timestamp;
  bool isRead;
  final IconData icon;
  final Color color;

  NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
    required this.isRead,
    required this.icon,
    required this.color,
  });

  // Create from API JSON data
  factory NotificationItem.fromApiJson(Map<String, dynamic> json) {
    final String typeString =
        json['Type']?.toString().toLowerCase() ?? 'system';
    final String title = json['Title'] ?? json['Subject'] ?? 'Notification';
    final String message =
        json['Message'] ?? json['Body'] ?? json['Content'] ?? '';
    final String id =
        json['NotificationID']?.toString() ?? json['ID']?.toString() ?? '';
    final bool isRead = json['IsRead'] == true || json['Read'] == true;

    // Parse timestamp
    DateTime timestamp;
    try {
      if (json['CreatedDate'] != null) {
        timestamp = DateTime.parse(json['CreatedDate'].toString());
      } else if (json['Timestamp'] != null) {
        timestamp = DateTime.parse(json['Timestamp'].toString());
      } else if (json['Date'] != null) {
        timestamp = DateTime.parse(json['Date'].toString());
      } else {
        timestamp = DateTime.now();
      }
    } catch (e) {
      timestamp = DateTime.now();
    }

    // Determine notification type and styling
    NotificationType type;
    IconData icon;
    Color color;

    switch (typeString) {
      case 'security':
      case 'alert':
      case 'warning':
        type = NotificationType.security;
        icon = Icons.security;
        color = Colors.red;
        break;
      case 'update':
      case 'maintenance':
      case 'system':
        type = NotificationType.updates;
        icon = Icons.system_update;
        color = Colors.blue;
        break;
      case 'promotion':
      case 'offer':
      case 'discount':
        type = NotificationType.promotions;
        icon = Icons.local_offer;
        color = Colors.orange;
        break;
      default:
        type = NotificationType.system;
        icon = Icons.notifications;
        color = Colors.grey;
    }

    // Override icon and color based on title content for better UX
    if (title.toLowerCase().contains('connection') ||
        title.toLowerCase().contains('connected')) {
      icon = Icons.wifi;
      color = Colors.green;
    } else if (title.toLowerCase().contains('disconnect') ||
        title.toLowerCase().contains('lost')) {
      icon = Icons.wifi_off;
      color = Colors.red;
    } else if (title.toLowerCase().contains('maintenance')) {
      icon = Icons.build;
      color = Colors.orange;
    } else if (title.toLowerCase().contains('update') ||
        title.toLowerCase().contains('version')) {
      icon = Icons.system_update;
      color = Colors.blue;
    } else if (title.toLowerCase().contains('offer') ||
        title.toLowerCase().contains('discount')) {
      icon = Icons.local_offer;
      color = Colors.orange;
    }

    return NotificationItem(
      id: id,
      title: title,
      message: message,
      type: type,
      timestamp: timestamp,
      isRead: isRead,
      icon: icon,
      color: color,
    );
  }

  // Create a copy with updated properties
  NotificationItem copyWith({
    String? id,
    String? title,
    String? message,
    NotificationType? type,
    DateTime? timestamp,
    bool? isRead,
    IconData? icon,
    Color? color,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }

  // Convert to JSON for local storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type.toString(),
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'icon': icon.codePoint,
      'color': color.value,
    };
  }

  // Create from JSON for local storage
  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id'],
      title: json['title'],
      message: json['message'],
      type: NotificationType.values.firstWhere(
        (e) => e.toString() == json['type'],
        orElse: () => NotificationType.system,
      ),
      timestamp: DateTime.parse(json['timestamp']),
      isRead: json['isRead'] ?? false,
      icon: IconData(
        json['icon'] ?? Icons.notifications.codePoint,
        fontFamily: 'MaterialIcons',
      ),
      color: Color(json['color']),
    );
  }

  @override
  String toString() {
    return 'NotificationItem(id: $id, title: $title, type: $type, isRead: $isRead)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationItem && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

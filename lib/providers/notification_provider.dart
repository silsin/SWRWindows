import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/notification_model.dart';

class NotificationProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<NotificationItem> _notifications = [];
  bool _isLoading = false;
  String? _error;
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Security', 'Updates', 'Promotions'];

  // Getters
  List<NotificationItem> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get selectedFilter => _selectedFilter;
  List<String> get filters => _filters;

  List<NotificationItem> get filteredNotifications {
    if (_selectedFilter == 'All') {
      return _notifications;
    }
    return _notifications.where((notification) {
      switch (_selectedFilter) {
        case 'Security':
          return notification.type == NotificationType.security;
        case 'Updates':
          return notification.type == NotificationType.updates;
        case 'Promotions':
          return notification.type == NotificationType.promotions;
        default:
          return true;
      }
    }).toList();
  }

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  // Fetch notifications from API
  Future<void> fetchNotifications(String token) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final response = await _apiService.cloudFetchNotifications(token: token);
      
      if (response['Status'] == 'Success' && response['Data'] != null) {
        final List<dynamic> notificationsData = response['Data'];
        _notifications = notificationsData.map((data) {
          return NotificationItem.fromApiJson(data);
        }).toList();
      } else {
        _error = response['Message'] ?? 'Failed to fetch notifications';
      }
    } catch (e) {
      _error = 'Error fetching notifications: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Mark notification as read
  Future<void> markAsRead(String notificationId, String token) async {
    try {
      final response = await _apiService.cloudReadNotification(
        token: token,
        notificationId: notificationId,
      );

      if (response['Status'] == 'Success') {
        final index = _notifications.indexWhere((n) => n.id == notificationId);
        if (index != -1) {
          _notifications[index] = _notifications[index].copyWith(isRead: true);
          notifyListeners();
        }
      }
    } catch (e) {}
  }

  // Mark all notifications as read
  Future<void> markAllAsRead(String token) async {
    try {
      final unreadNotifications = _notifications.where((n) => !n.isRead).toList();
      
      for (final notification in unreadNotifications) {
        await markAsRead(notification.id, token);
      }
    } catch (e) {}
  }

  // Delete notification (local only for now)
  void deleteNotification(String id) {
    _notifications.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  // Set filter
  void setFilter(String filter) {
    _selectedFilter = filter;
    notifyListeners();
  }

  // Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  // Refresh notifications
  Future<void> refresh(String token) async {
    await fetchNotifications(token);
  }
}

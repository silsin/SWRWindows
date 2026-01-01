class UserModel {
  final String username;
  final String accountType; // 'Premium', 'Basic', 'Free'
  final double dataUsage; // in GB
  final double dataLimit; // in GB
  final DateTime? subscriptionExpiry; // When subscription ends
  final DateTime? lastLoginTime;
  final DateTime? lastConnectionTime;
  final Duration? currentConnectionDuration;
  final DateTime? connectionStartTime;
  final Duration?
  lastConnectionDuration; // Store the last completed connection duration

  // Connection Statistics
  final Duration totalConnectionTime; // Cumulative time spent connected
  final int totalConnections; // Number of successful connections
  final int
  totalConnectionAttempts; // Total connection attempts (including failed)
  final int failedConnections; // Number of failed connection attempts
  final Duration? longestConnectionDuration; // Longest single session
  final Duration? shortestConnectionDuration; // Shortest single session

  // Server Usage Tracking
  final String? lastConnectedServer; // Name of last server used
  final String?
  lastConnectedProtocol; // Last protocol used (OpenVPN, IKEv2, etc.)
  final String? favoriteServer; // Most frequently used server
  final Map<String, int> serverUsageCount; // Count of connections per server
  final Map<String, int>
  protocolUsageCount; // Count of connections per protocol

  // Daily/Weekly Stats
  final Duration dailyConnectionTime; // Time connected today
  final Duration weeklyConnectionTime; // Time connected this week
  final int connectionsToday; // Number of connections today
  final int connectionsThisWeek; // Number of connections this week
  final DateTime? lastActiveDate; // Last day user was active

  // CloudIOS/Panel API Fields
  final int? userId; // UserID from API
  final String? email; // Email address
  final String? mobile; // Mobile number
  final String? groupName; // Group name (e.g., "60mah")
  final String? profileTitle; // Profile title (e.g., "net")
  final String? remainedTraffic; // Remaining traffic (e.g., "0 B")
  final int? limitOnlineUser; // Online user limit
  final String?
  expireTypeDesc; // Expiration type description (e.g., "Relative")
  final String?
  expirePeriodDesc; // Expiration period description (e.g., "Month")
  final DateTime? creationTime; // Account creation time
  final DateTime? firstLogin; // First login time
  final String? rateLimit; // Rate limit (e.g., "/")
  final int? onlineCount; // Current online count
  final String? remainedTime; // Remained time in days (e.g., "1,816")
  final bool? isTrafficBase; // Whether account is traffic-based
  final int? expired; // Expiration status (0 = not expired, 1 = expired)

  UserModel({
    required this.username,
    this.accountType = 'Basic',
    this.dataUsage = 0.0,
    this.dataLimit = 10.0,
    this.subscriptionExpiry,
    this.lastLoginTime,
    this.lastConnectionTime,
    this.currentConnectionDuration,
    this.connectionStartTime,
    this.lastConnectionDuration,
    // Connection Statistics
    this.totalConnectionTime = Duration.zero,
    this.totalConnections = 0,
    this.totalConnectionAttempts = 0,
    this.failedConnections = 0,
    this.longestConnectionDuration,
    this.shortestConnectionDuration,
    // Server Usage Tracking
    this.lastConnectedServer,
    this.lastConnectedProtocol,
    this.favoriteServer,
    this.serverUsageCount = const {},
    this.protocolUsageCount = const {},
    // Daily/Weekly Stats
    this.dailyConnectionTime = Duration.zero,
    this.weeklyConnectionTime = Duration.zero,
    this.connectionsToday = 0,
    this.connectionsThisWeek = 0,
    this.lastActiveDate,
    // CloudIOS/Panel API Fields
    this.userId,
    this.email,
    this.mobile,
    this.groupName,
    this.profileTitle,
    this.remainedTraffic,
    this.limitOnlineUser,
    this.expireTypeDesc,
    this.expirePeriodDesc,
    this.creationTime,
    this.firstLogin,
    this.rateLimit,
    this.onlineCount,
    this.remainedTime,
    this.isTrafficBase,
    this.expired,
  });

  // Create from JSON
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      username: json['username'] ?? '',
      accountType: json['accountType'] ?? 'Basic',
      dataUsage: (json['dataUsage'] ?? 0.0).toDouble(),
      dataLimit: (json['dataLimit'] ?? 10.0).toDouble(),
      subscriptionExpiry: json['subscriptionExpiry'] != null
          ? DateTime.parse(json['subscriptionExpiry'])
          : null,
      lastLoginTime: json['lastLoginTime'] != null
          ? DateTime.parse(json['lastLoginTime'])
          : null,
      lastConnectionTime: json['lastConnectionTime'] != null
          ? DateTime.parse(json['lastConnectionTime'])
          : null,
      currentConnectionDuration: json['currentConnectionDuration'] != null
          ? Duration(milliseconds: json['currentConnectionDuration'])
          : null,
      connectionStartTime: json['connectionStartTime'] != null
          ? DateTime.parse(json['connectionStartTime'])
          : null,
      lastConnectionDuration: json['lastConnectionDuration'] != null
          ? Duration(milliseconds: json['lastConnectionDuration'])
          : null,
      // Connection Statistics
      totalConnectionTime: json['totalConnectionTime'] != null
          ? Duration(milliseconds: json['totalConnectionTime'])
          : Duration.zero,
      totalConnections: json['totalConnections'] ?? 0,
      totalConnectionAttempts: json['totalConnectionAttempts'] ?? 0,
      failedConnections: json['failedConnections'] ?? 0,
      longestConnectionDuration: json['longestConnectionDuration'] != null
          ? Duration(milliseconds: json['longestConnectionDuration'])
          : null,
      shortestConnectionDuration: json['shortestConnectionDuration'] != null
          ? Duration(milliseconds: json['shortestConnectionDuration'])
          : null,
      // Server Usage Tracking
      lastConnectedServer: json['lastConnectedServer'],
      lastConnectedProtocol: json['lastConnectedProtocol'],
      favoriteServer: json['favoriteServer'],
      serverUsageCount: Map<String, int>.from(json['serverUsageCount'] ?? {}),
      protocolUsageCount: Map<String, int>.from(
        json['protocolUsageCount'] ?? {},
      ),
      // Daily/Weekly Stats
      dailyConnectionTime: json['dailyConnectionTime'] != null
          ? Duration(milliseconds: json['dailyConnectionTime'])
          : Duration.zero,
      weeklyConnectionTime: json['weeklyConnectionTime'] != null
          ? Duration(milliseconds: json['weeklyConnectionTime'])
          : Duration.zero,
      connectionsToday: json['connectionsToday'] ?? 0,
      connectionsThisWeek: json['connectionsThisWeek'] ?? 0,
      lastActiveDate: json['lastActiveDate'] != null
          ? DateTime.parse(json['lastActiveDate'])
          : null,
      // CloudIOS/Panel API Fields
      userId: json['userId'],
      email: json['email'],
      mobile: json['mobile'],
      groupName: json['groupName'],
      profileTitle: json['profileTitle'],
      remainedTraffic: json['remainedTraffic'],
      limitOnlineUser: json['limitOnlineUser'],
      expireTypeDesc: json['expireTypeDesc'],
      expirePeriodDesc: json['expirePeriodDesc'],
      creationTime: json['creationTime'] != null
          ? DateTime.parse(json['creationTime'])
          : null,
      firstLogin: json['firstLogin'] != null
          ? DateTime.parse(json['firstLogin'])
          : null,
      rateLimit: json['rateLimit'],
      onlineCount: json['onlineCount'],
      remainedTime: json['remainedTime'],
      isTrafficBase: json['isTrafficBase'],
      expired: json['expired'],
    );
  }

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'accountType': accountType,
      'dataUsage': dataUsage,
      'dataLimit': dataLimit,
      'subscriptionExpiry': subscriptionExpiry?.toIso8601String(),
      'lastLoginTime': lastLoginTime?.toIso8601String(),
      'lastConnectionTime': lastConnectionTime?.toIso8601String(),
      'currentConnectionDuration': currentConnectionDuration?.inMilliseconds,
      'connectionStartTime': connectionStartTime?.toIso8601String(),
      'lastConnectionDuration': lastConnectionDuration?.inMilliseconds,
      // Connection Statistics
      'totalConnectionTime': totalConnectionTime.inMilliseconds,
      'totalConnections': totalConnections,
      'totalConnectionAttempts': totalConnectionAttempts,
      'failedConnections': failedConnections,
      'longestConnectionDuration': longestConnectionDuration?.inMilliseconds,
      'shortestConnectionDuration': shortestConnectionDuration?.inMilliseconds,
      // Server Usage Tracking
      'lastConnectedServer': lastConnectedServer,
      'lastConnectedProtocol': lastConnectedProtocol,
      'favoriteServer': favoriteServer,
      'serverUsageCount': serverUsageCount,
      'protocolUsageCount': protocolUsageCount,
      // Daily/Weekly Stats
      'dailyConnectionTime': dailyConnectionTime.inMilliseconds,
      'weeklyConnectionTime': weeklyConnectionTime.inMilliseconds,
      'connectionsToday': connectionsToday,
      'connectionsThisWeek': connectionsThisWeek,
      'lastActiveDate': lastActiveDate?.toIso8601String(),
      // CloudIOS/Panel API Fields
      'userId': userId,
      'email': email,
      'mobile': mobile,
      'groupName': groupName,
      'profileTitle': profileTitle,
      'remainedTraffic': remainedTraffic,
      'limitOnlineUser': limitOnlineUser,
      'expireTypeDesc': expireTypeDesc,
      'expirePeriodDesc': expirePeriodDesc,
      'creationTime': creationTime?.toIso8601String(),
      'firstLogin': firstLogin?.toIso8601String(),
      'rateLimit': rateLimit,
      'onlineCount': onlineCount,
      'remainedTime': remainedTime,
      'isTrafficBase': isTrafficBase,
      'expired': expired,
    };
  }

  // Create a copy with updated values
  UserModel copyWith({
    String? username,
    String? accountType,
    double? dataUsage,
    double? dataLimit,
    DateTime? subscriptionExpiry,
    DateTime? lastLoginTime,
    DateTime? lastConnectionTime,
    Duration? currentConnectionDuration,
    DateTime? connectionStartTime,
    Duration? lastConnectionDuration,
    // Connection Statistics
    Duration? totalConnectionTime,
    int? totalConnections,
    int? totalConnectionAttempts,
    int? failedConnections,
    Duration? longestConnectionDuration,
    Duration? shortestConnectionDuration,
    // Server Usage Tracking
    String? lastConnectedServer,
    String? lastConnectedProtocol,
    String? favoriteServer,
    Map<String, int>? serverUsageCount,
    Map<String, int>? protocolUsageCount,
    // Daily/Weekly Stats
    Duration? dailyConnectionTime,
    Duration? weeklyConnectionTime,
    int? connectionsToday,
    int? connectionsThisWeek,
    DateTime? lastActiveDate,
    // CloudIOS/Panel API Fields
    int? userId,
    String? email,
    String? mobile,
    String? groupName,
    String? profileTitle,
    String? remainedTraffic,
    int? limitOnlineUser,
    String? expireTypeDesc,
    String? expirePeriodDesc,
    DateTime? creationTime,
    DateTime? firstLogin,
    String? rateLimit,
    int? onlineCount,
    String? remainedTime,
    bool? isTrafficBase,
    int? expired,
  }) {
    return UserModel(
      username: username ?? this.username,
      accountType: accountType ?? this.accountType,
      dataUsage: dataUsage ?? this.dataUsage,
      dataLimit: dataLimit ?? this.dataLimit,
      subscriptionExpiry: subscriptionExpiry ?? this.subscriptionExpiry,
      lastLoginTime: lastLoginTime ?? this.lastLoginTime,
      lastConnectionTime: lastConnectionTime ?? this.lastConnectionTime,
      currentConnectionDuration:
          currentConnectionDuration ?? this.currentConnectionDuration,
      connectionStartTime: connectionStartTime ?? this.connectionStartTime,
      lastConnectionDuration:
          lastConnectionDuration ?? this.lastConnectionDuration,
      // Connection Statistics
      totalConnectionTime: totalConnectionTime ?? this.totalConnectionTime,
      totalConnections: totalConnections ?? this.totalConnections,
      totalConnectionAttempts:
          totalConnectionAttempts ?? this.totalConnectionAttempts,
      failedConnections: failedConnections ?? this.failedConnections,
      longestConnectionDuration:
          longestConnectionDuration ?? this.longestConnectionDuration,
      shortestConnectionDuration:
          shortestConnectionDuration ?? this.shortestConnectionDuration,
      // Server Usage Tracking
      lastConnectedServer: lastConnectedServer ?? this.lastConnectedServer,
      lastConnectedProtocol:
          lastConnectedProtocol ?? this.lastConnectedProtocol,
      favoriteServer: favoriteServer ?? this.favoriteServer,
      serverUsageCount: serverUsageCount ?? this.serverUsageCount,
      protocolUsageCount: protocolUsageCount ?? this.protocolUsageCount,
      // Daily/Weekly Stats
      dailyConnectionTime: dailyConnectionTime ?? this.dailyConnectionTime,
      weeklyConnectionTime: weeklyConnectionTime ?? this.weeklyConnectionTime,
      connectionsToday: connectionsToday ?? this.connectionsToday,
      connectionsThisWeek: connectionsThisWeek ?? this.connectionsThisWeek,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      // CloudIOS/Panel API Fields
      userId: userId ?? this.userId,
      email: email ?? this.email,
      mobile: mobile ?? this.mobile,
      groupName: groupName ?? this.groupName,
      profileTitle: profileTitle ?? this.profileTitle,
      remainedTraffic: remainedTraffic ?? this.remainedTraffic,
      limitOnlineUser: limitOnlineUser ?? this.limitOnlineUser,
      expireTypeDesc: expireTypeDesc ?? this.expireTypeDesc,
      expirePeriodDesc: expirePeriodDesc ?? this.expirePeriodDesc,
      creationTime: creationTime ?? this.creationTime,
      firstLogin: firstLogin ?? this.firstLogin,
      rateLimit: rateLimit ?? this.rateLimit,
      onlineCount: onlineCount ?? this.onlineCount,
      remainedTime: remainedTime ?? this.remainedTime,
      isTrafficBase: isTrafficBase ?? this.isTrafficBase,
      expired: expired ?? this.expired,
    );
  }

  // Get formatted time ago string
  String getLastLoginTimeAgo() {
    if (lastLoginTime == null) return 'Never';

    final now = DateTime.now();
    final difference = now.difference(lastLoginTime!);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
    } else {
      return 'Just now';
    }
  }

  // Get formatted connection duration
  String getCurrentConnectionDuration() {
    if (connectionStartTime == null) return '';

    final now = DateTime.now();
    final duration = now.difference(connectionStartTime!);

    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
  }

  // Get data usage percentage
  double get dataUsagePercentage => (dataUsage / dataLimit) * 100;

  // Get formatted data usage string
  String get formattedDataUsage =>
      '${dataUsage.toStringAsFixed(1)} GB / ${dataLimit.toStringAsFixed(1)} GB';

  // Check if user is premium
  bool get isPremium => accountType.toLowerCase() == 'premium';

  // Get average connection duration
  Duration get averageConnectionDuration {
    if (totalConnections == 0) return Duration.zero;
    return Duration(
      milliseconds: totalConnectionTime.inMilliseconds ~/ totalConnections,
    );
  }

  // Get formatted total connection time
  String get formattedTotalConnectionTime {
    final hours = totalConnectionTime.inHours;
    final minutes = totalConnectionTime.inMinutes % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${totalConnectionTime.inSeconds}s';
    }
  }

  // Get formatted average connection duration
  String get formattedAverageConnectionDuration {
    final avg = averageConnectionDuration;
    final hours = avg.inHours;
    final minutes = avg.inMinutes % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${avg.inSeconds}s';
    }
  }

  // Get formatted longest connection duration
  String get formattedLongestConnectionDuration {
    if (longestConnectionDuration == null) return 'N/A';

    final duration = longestConnectionDuration!;
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${duration.inSeconds}s';
    }
  }

  // Get formatted daily connection time
  String get formattedDailyConnectionTime {
    final hours = dailyConnectionTime.inHours;
    final minutes = dailyConnectionTime.inMinutes % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${dailyConnectionTime.inSeconds}s';
    }
  }

  // Get formatted weekly connection time
  String get formattedWeeklyConnectionTime {
    final hours = weeklyConnectionTime.inHours;
    final minutes = weeklyConnectionTime.inMinutes % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${weeklyConnectionTime.inSeconds}s';
    }
  }

  // Get most used server
  String get mostUsedServer {
    if (serverUsageCount.isEmpty) return 'N/A';

    String mostUsed = serverUsageCount.keys.first;
    int maxCount = serverUsageCount.values.first;

    for (final entry in serverUsageCount.entries) {
      if (entry.value > maxCount) {
        mostUsed = entry.key;
        maxCount = entry.value;
      }
    }

    return mostUsed;
  }

  // Get most used protocol
  String get mostUsedProtocol {
    if (protocolUsageCount.isEmpty) return 'N/A';

    String mostUsed = protocolUsageCount.keys.first;
    int maxCount = protocolUsageCount.values.first;

    for (final entry in protocolUsageCount.entries) {
      if (entry.value > maxCount) {
        mostUsed = entry.key;
        maxCount = entry.value;
      }
    }

    return mostUsed;
  }

  // Check if user was active today
  bool get wasActiveToday {
    if (lastActiveDate == null) return false;
    final today = DateTime.now();
    final lastActive = lastActiveDate!;
    return today.year == lastActive.year &&
        today.month == lastActive.month &&
        today.day == lastActive.day;
  }

  // Check if user was active this week
  bool get wasActiveThisWeek {
    if (lastActiveDate == null) return false;
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    return lastActiveDate!.isAfter(weekStart);
  }

  // Get connection success rate as percentage
  double get connectionSuccessRate {
    if (totalConnectionAttempts == 0) return 0.0;
    return (totalConnections / totalConnectionAttempts) * 100;
  }

  // Get formatted connection success rate
  String get formattedConnectionSuccessRate {
    return '${connectionSuccessRate.toStringAsFixed(1)}%';
  }

  // Get connection reliability status
  String get connectionReliabilityStatus {
    final rate = connectionSuccessRate;
    if (rate >= 95) return 'Excellent';
    if (rate >= 85) return 'Good';
    if (rate >= 70) return 'Fair';
    if (rate >= 50) return 'Poor';
    return 'Very Poor';
  }

  // Get days remaining until subscription expires
  int get daysRemaining {
    if (subscriptionExpiry == null) return 0;
    final now = DateTime.now();
    final difference = subscriptionExpiry!.difference(now);
    return difference.inDays;
  }

  // Get hours remaining until subscription expires
  int get hoursRemaining {
    if (subscriptionExpiry == null) return 0;
    final now = DateTime.now();
    final difference = subscriptionExpiry!.difference(now);
    return difference.inHours;
  }

  // Check if subscription is expired
  bool get isSubscriptionExpired {
    if (subscriptionExpiry == null) return false;
    return DateTime.now().isAfter(subscriptionExpiry!);
  }

  // Check if subscription is expiring soon (within 7 days)
  bool get isSubscriptionExpiringSoon {
    if (subscriptionExpiry == null) return false;
    return daysRemaining <= 7 && daysRemaining > 0;
  }

  // Get formatted subscription expiry date
  String get formattedSubscriptionExpiry {
    if (subscriptionExpiry == null) return 'No expiry date';

    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${months[subscriptionExpiry!.month - 1]} ${subscriptionExpiry!.day}, ${subscriptionExpiry!.year}';
  }

  // Get formatted time remaining string
  String get formattedTimeRemaining {
    if (subscriptionExpiry == null) return 'Unlimited';

    if (isSubscriptionExpired) return 'Expired';

    final days = daysRemaining;

    if (days > 30) {
      final months = (days / 30).floor();
      final remainingDays = days % 30;
      if (remainingDays > 0) {
        return '$months month${months == 1 ? '' : 's'}, $remainingDays day${remainingDays == 1 ? '' : 's'}';
      }
      return '$months month${months == 1 ? '' : 's'}';
    } else if (days > 0) {
      return '$days day${days == 1 ? '' : 's'}';
    } else {
      final hours = hoursRemaining;
      if (hours > 0) {
        return '$hours hour${hours == 1 ? '' : 's'}';
      }
      return 'Less than 1 hour';
    }
  }

  // Get subscription status color
  String get subscriptionStatusColor {
    if (subscriptionExpiry == null) return 'green'; // No expiry = unlimited
    if (isSubscriptionExpired) return 'red';
    if (daysRemaining <= 3) return 'red';
    if (daysRemaining <= 7) return 'orange';
    if (daysRemaining <= 14) return 'amber';
    return 'green';
  }
}

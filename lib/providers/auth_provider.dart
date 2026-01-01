import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/secure_credentials_service.dart';
import '../config/environment_config.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  bool _isLoggedIn = false;
  bool _hasSubscription = false;
  String? _username;
  String? _password;
  String? _token;
  int? _userId;
  int? _languageId;
  UserModel? _user;
  Timer? _connectionTimer;

  // Secure credentials service
  final SecureCredentialsService _credentialsService =
      SecureCredentialsService();

  bool get isLoggedIn => _isLoggedIn;
  bool get hasSubscription => _hasSubscription;
  String? get username => _username;
  String? get password => _password;
  String? get token => _token;
  int? get userId => _userId;
  int? get languageId => _languageId;
  UserModel? get user => _user;

  // Credentials service getter
  SecureCredentialsService get credentialsService => _credentialsService;

  AuthProvider() {
    _loadAuthState();
  }

  Future<void> _loadAuthState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      _hasSubscription = prefs.getBool('hasSubscription') ?? false;
      _username = prefs.getString('username');
      _token = prefs.getString('token');
      _userId = prefs.getInt('userId');
      _languageId = prefs.getInt('languageId');

      // Load password from secure storage
      if (_isLoggedIn && _username != null) {
        try {
          final credentials = await _credentialsService.getCredentials();
          _password = credentials['password'];
        } catch (e) {}
      }

      // Load user data
      final userJson = prefs.getString('userData');
      if (userJson != null) {
        try {
          final userMap = Map<String, dynamic>.from(
            jsonDecode(userJson) as Map,
          );
          _user = UserModel.fromJson(userMap);

          // If user has an active connection, restart the connection timer
          if (_user != null && _user!.connectionStartTime != null) {
            _startConnectionTimer();
          }
        } catch (e) {}
      }

      // Fetch fresh user profile data if logged in with token
      if (_isLoggedIn && _token != null && _userId != null) {
        try {
          // Set the global auth token for API service
          ApiService.setCloudAuthToken(_token);
          await fetchUserProfile();
        } catch (e) {
          print('⚠️ Failed to fetch user profile on app startup: $e');
        }
      }

      notifyListeners();
    } catch (e) {}
  }

  Future<bool> login(
    String username,
    String password, {
    String? deviceId,
  }) async {
     try {
      // Check for dummy test credentials first (for UI testing)
      if (_isDummyTestCredentials(username, password)) {
        _isLoggedIn = true;
        _username = username;
        _password = password;
        _token = 'test_token_${DateTime.now().millisecondsSinceEpoch}';
        _hasSubscription = username.toLowerCase().contains('premium');

        // Store credentials securely for VPN connections
        await _credentialsService.storeCredentials(username, password);

        // Verify storage worked
        final testCredentials = await _credentialsService.getCredentials();

        // Create or update user data
        await _createOrUpdateUser(
          username: username,
          accountType: _hasSubscription ? 'Premium' : 'Basic',
          dataUsage: 2.5, // Simulated data usage
          dataLimit: _hasSubscription ? 50.0 : 10.0,
        );

        // Save to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setBool('hasSubscription', _hasSubscription);
        await prefs.setString('username', username);
        await prefs.setString('token', _token!);

        // Debug loggingnotifyListeners();
        return true;
      }

      final ApiService apiService = ApiService();

      // Make API call using environment-specific configuration
    
      final response = await apiService.login(
        username: username,
        password: password,
        deviceId: deviceId ?? '',
      );

      // Handle different response formats for different environments
      String? token;
      int? userId;
      int? languageId;
      switch (EnvironmentConfig.currentEnvironment) {
        case Environment.cloudios:
          // CloudIOS ResponseLoginJson: Data can be a list of LoginData
          if (response['Data'] is List &&
              (response['Data'] as List).isNotEmpty) {
            final first = response['Data'][0];

            token = first['Token'] ?? first['token'];
            userId = (first['UserID'] is int)
                ? first['UserID']
                : int.tryParse(first['UserID']?.toString() ?? '');
            languageId = (first['LanguageID'] is int)
                ? first['LanguageID']
                : int.tryParse(first['LanguageID']?.toString() ?? '');
          } else if (response['Data'] is Map) {
            token = response['Data']['Token'] ?? response['Data']['token'];
          } else {
            token = response['token'] ?? response['access_token'];
          }
          break;
        case Environment.ibsng:
          token = response['token'];
          break;
        case Environment.swr:
          token = response['auth_token'];
          break;
        case Environment.custom:
          token = response['jwt_token'];
          break;
      }

      if (token != null) {
        _isLoggedIn = true;
        _username = username;
        _password = password; // Store password for VPN connections
        _token = token;
        _userId = userId ?? _userId;
        _languageId = languageId ?? _languageId;

        // Store credentials securely for VPN connections
        await _credentialsService.storeCredentials(username, password);

        // Verify storage worked
        final testCredentials = await _credentialsService.getCredentials();

        // Save to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('username', username);
        await prefs.setString('token', token);
        if (_userId != null) await prefs.setInt('userId', _userId!);
        if (_languageId != null) await prefs.setInt('languageId', _languageId!);

        // Try to find user/subscription data in response
        String accountType = 'Basic';
        double dataUsage = 0.0;
        double dataLimit = 10.0;
        DateTime? subscriptionExpiry;

        // Check for user info in various possible locations
        Map<String, dynamic>? userData;
        if (response['Data'] is List && (response['Data'] as List).isNotEmpty) {
          userData = response['Data'][0];
        } else if (response['Data'] is Map) {
          userData = response['Data'];
        } else if (response['user'] != null) {
          userData = response['user'];
        } else if (response['UserInfo'] != null) {
          userData = response['UserInfo'];
        }

        if (userData != null) {
          // Try to extract subscription info
          accountType =
              userData['AccountType'] ??
              userData['account_type'] ??
              userData['PlanType'] ??
              userData['plan_type'] ??
              userData['SubscriptionType'] ??
              'Basic';

          dataUsage =
              (userData['DataUsage'] ??
                      userData['data_usage'] ??
                      userData['UsedData'] ??
                      0.0)
                  .toDouble();

          dataLimit =
              (userData['DataLimit'] ??
                      userData['data_limit'] ??
                      userData['TotalData'] ??
                      10.0)
                  .toDouble();

          // Try to find expiry date
          final expiryField =
              userData['ExpiryDate'] ??
              userData['expiry_date'] ??
              userData['SubscriptionExpiry'] ??
              userData['subscription_expiry'] ??
              userData['ValidUntil'] ??
              userData['valid_until'] ??
              userData['ExpireDate'];

          if (expiryField != null) {
            try {
              subscriptionExpiry = DateTime.parse(expiryField.toString());
             } catch (e) {
              print('⚠️ Could not parse expiry date: $expiryField');
            }
          }
 
        } else {
          print('⚠️ No user data found in response, using defaults');
        }
 
        // Create or update user data for API login
        await _createOrUpdateUser(
          username: username,
          accountType: accountType,
          dataUsage: dataUsage,
          dataLimit: dataLimit,
          subscriptionExpiry: subscriptionExpiry,
        );

        // Set global token for API service (CloudIOS header 'authorization')
        ApiService.setCloudAuthToken(_token);

        // Fetch detailed user profile after login (if userId available)
        if (_userId != null) {
           await fetchUserProfile();
        }

        // Debug logging
         notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Check if the credentials match dummy test accounts
  bool _isDummyTestCredentials(String username, String password) {
    final dummyAccounts = {
      'testuser': 'password123',
      'demo': 'demo123',
      'admin': 'admin123',
      'user1': '123456',
      'foxvpn': 'foxvpn123',
      'premium_user': 'premium123',
      'test@email.com': 'test123',
      'demo@foxvpn.com': 'demo123',
    };

    return dummyAccounts.containsKey(username.toLowerCase()) &&
        dummyAccounts[username.toLowerCase()] == password;
  }

  Future<void> logout() async {
    try {
      _isLoggedIn = false;
      _hasSubscription = false;
      _username = null;
      _password = null;
      _token = null;
      _user = null;
      _stopConnectionTimer();

      // Clear stored credentials
      await _credentialsService.clearCredentials();

      // Clear local storage
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('isLoggedIn');
      await prefs.remove('hasSubscription');
      await prefs.remove('username');
      await prefs.remove('token');
      await prefs.remove('userData');

      notifyListeners();
    } catch (e) {}
  }

  Future<void> checkAuthState() async {
    await _loadAuthState();
  }

  Future<void> clearAllData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      _isLoggedIn = false;
      _hasSubscription = false;
      _username = null;
      _password = null;
      _token = null;
      _user = null;
      _stopConnectionTimer();

      // Clear stored credentials
      await _credentialsService.clearCredentials();

      notifyListeners();
    } catch (e) {}
  }

  // Save user data to SharedPreferences
  Future<void> _saveUserData() async {
    if (_user != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userData', jsonEncode(_user!.toJson()));
      } catch (e) {}
    }
  }

  // Create or update user data
  Future<void> _createOrUpdateUser({
    required String username,
    String? accountType,
    double? dataUsage,
    double? dataLimit,
    DateTime? subscriptionExpiry,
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
  }) async {
    final now = DateTime.now();

    if (_user == null) {
      // Create new user
      _user = UserModel(
        username: username,
        accountType: accountType ?? 'Basic',
        dataUsage: dataUsage ?? 0.0,
        dataLimit: dataLimit ?? 10.0,
        subscriptionExpiry: subscriptionExpiry,
        lastLoginTime: now,
        // CloudIOS/Panel API Fields
        userId: userId,
        email: email,
        mobile: mobile,
        groupName: groupName,
        profileTitle: profileTitle,
        remainedTraffic: remainedTraffic,
        limitOnlineUser: limitOnlineUser,
        expireTypeDesc: expireTypeDesc,
        expirePeriodDesc: expirePeriodDesc,
        creationTime: creationTime,
        firstLogin: firstLogin,
        rateLimit: rateLimit,
        onlineCount: onlineCount,
        remainedTime: remainedTime,
        isTrafficBase: isTrafficBase,
        expired: expired,
      );
    } else {
      // Update existing user
      _user = _user!.copyWith(
        username: username,
        accountType: accountType ?? _user!.accountType,
        dataUsage: dataUsage ?? _user!.dataUsage,
        dataLimit: dataLimit ?? _user!.dataLimit,
        subscriptionExpiry: subscriptionExpiry ?? _user!.subscriptionExpiry,
        lastLoginTime: now,
        // CloudIOS/Panel API Fields
        userId: userId ?? _user!.userId,
        email: email ?? _user!.email,
        mobile: mobile ?? _user!.mobile,
        groupName: groupName ?? _user!.groupName,
        profileTitle: profileTitle ?? _user!.profileTitle,
        remainedTraffic: remainedTraffic ?? _user!.remainedTraffic,
        limitOnlineUser: limitOnlineUser ?? _user!.limitOnlineUser,
        expireTypeDesc: expireTypeDesc ?? _user!.expireTypeDesc,
        expirePeriodDesc: expirePeriodDesc ?? _user!.expirePeriodDesc,
        creationTime: creationTime ?? _user!.creationTime,
        firstLogin: firstLogin ?? _user!.firstLogin,
        rateLimit: rateLimit ?? _user!.rateLimit,
        onlineCount: onlineCount ?? _user!.onlineCount,
        remainedTime: remainedTime ?? _user!.remainedTime,
        isTrafficBase: isTrafficBase ?? _user!.isTrafficBase,
        expired: expired ?? _user!.expired,
      );
    }

    await _saveUserData();
    notifyListeners();
  }

  // Start connection timer
  void _startConnectionTimer() {
    _stopConnectionTimer();
    int saveCounter = 0; // Counter to save data every 10 seconds
    _connectionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_user != null && _user!.connectionStartTime != null) {
        _user = _user!.copyWith(
          currentConnectionDuration: DateTime.now().difference(
            _user!.connectionStartTime!,
          ),
        );

        // Save to SharedPreferences every 10 seconds to persist data
        saveCounter++;
        if (saveCounter >= 10) {
          saveCounter = 0;
          _saveUserData().then((_) {}).catchError((e) {});
        }

        notifyListeners();
      }
    });
  }

  // Stop connection timer
  void _stopConnectionTimer() {
    _connectionTimer?.cancel();
    _connectionTimer = null;
  }

  // Track VPN connection start
  Future<void> onVpnConnected({String? serverName, String? protocol}) async {
    if (_user != null) {
      final now = DateTime.now(); // Calculate updated analytics
      final updatedAnalytics = _calculateConnectionStartAnalytics(
        user: _user!,
        serverName: serverName,
        protocol: protocol,
        connectionTime: now,
      );

      _user = _user!.copyWith(
        lastConnectionTime: now,
        connectionStartTime: now,
        currentConnectionDuration: Duration.zero,
        // Update analytics
        totalConnections: updatedAnalytics['totalConnections'],
        connectionsToday: updatedAnalytics['connectionsToday'],
        connectionsThisWeek: updatedAnalytics['connectionsThisWeek'],
        lastConnectedServer: serverName,
        lastConnectedProtocol: protocol,
        serverUsageCount: updatedAnalytics['serverUsageCount'],
        protocolUsageCount: updatedAnalytics['protocolUsageCount'],
        lastActiveDate: now,
      );
      await _saveUserData();
      _startConnectionTimer();
      notifyListeners();
    } else {
      // Create user if it doesn't exist
      await _createOrUpdateUser(
        username: _username ?? 'User',
        accountType: _hasSubscription ? 'Premium' : 'Basic',
      );
      // Try again now that user exists
      if (_user != null) {
        final now = DateTime.now(); // Calculate updated analytics
        final updatedAnalytics = _calculateConnectionStartAnalytics(
          user: _user!,
          serverName: serverName,
          protocol: protocol,
          connectionTime: now,
        );

        _user = _user!.copyWith(
          lastConnectionTime: now,
          connectionStartTime: now,
          currentConnectionDuration: Duration.zero,
          // Update analytics
          totalConnections: updatedAnalytics['totalConnections'],
          connectionsToday: updatedAnalytics['connectionsToday'],
          connectionsThisWeek: updatedAnalytics['connectionsThisWeek'],
          lastConnectedServer: serverName,
          lastConnectedProtocol: protocol,
          serverUsageCount: updatedAnalytics['serverUsageCount'],
          protocolUsageCount: updatedAnalytics['protocolUsageCount'],
          lastActiveDate: now,
        );
        await _saveUserData();
        _startConnectionTimer();
        notifyListeners();
      }
    }
  }

  // Track VPN connection end
  Future<void> onVpnDisconnected() async {
    if (_user != null) {
      // Calculate final connection duration before clearing
      Duration? finalDuration;
      if (_user!.connectionStartTime != null) {
        finalDuration = DateTime.now().difference(_user!.connectionStartTime!);
      }

      // Calculate updated analytics
      final updatedAnalytics = _calculateConnectionEndAnalytics(
        user: _user!,
        sessionDuration: finalDuration,
      );

      // Update user with final duration and analytics, then clear connection data
      _user = _user!.copyWith(
        lastConnectionDuration: finalDuration, // Store the final duration
        connectionStartTime: null,
        currentConnectionDuration: null,
        // Update analytics
        totalConnectionTime: updatedAnalytics['totalConnectionTime'],
        longestConnectionDuration:
            updatedAnalytics['longestConnectionDuration'],
        shortestConnectionDuration:
            updatedAnalytics['shortestConnectionDuration'],
        dailyConnectionTime: updatedAnalytics['dailyConnectionTime'],
        weeklyConnectionTime: updatedAnalytics['weeklyConnectionTime'],
        favoriteServer: updatedAnalytics['favoriteServer'],
      );
      await _saveUserData();
      _stopConnectionTimer();
      notifyListeners();
    } else {
      // Create user if it doesn't exist
      await _createOrUpdateUser(
        username: _username ?? 'User',
        accountType: _hasSubscription ? 'Premium' : 'Basic',
      );
      _stopConnectionTimer(); // Stop timer anywaynotifyListeners();
    }
  }

  // Manual test method to trigger connection tracking
  Future<void> testConnectionTracking() async {
    await onVpnConnected(serverName: 'Test Server', protocol: 'OpenVPN');
  }

  // Force save current user data (for debugging)
  Future<void> forceSaveUserData() async {
    await _saveUserData();
  }

  // Get current connection duration for debugging
  String getDebugConnectionInfo() {
    if (_user?.connectionStartTime != null) {
      final duration = DateTime.now().difference(_user!.connectionStartTime!);
      return 'Connected for: ${duration.inHours}h ${duration.inMinutes % 60}m ${duration.inSeconds % 60}s';
    }
    return 'No active connection';
  }

  // Update data usage
  Future<void> updateDataUsage(double newUsage) async {
    if (_user != null) {
      _user = _user!.copyWith(dataUsage: newUsage);
      await _saveUserData();
      notifyListeners();
    }
  }

  // Update account type
  Future<void> updateAccountType(String accountType) async {
    if (_user != null) {
      _user = _user!.copyWith(accountType: accountType);
      await _saveUserData();
      notifyListeners();
    }
  }

  Future<void> setSubscriptionStatus(bool hasSubscription) async {
    try {
      _hasSubscription = hasSubscription;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasSubscription', hasSubscription);
      notifyListeners();
    } catch (e) {}
  }

  /// Restore session from external source (e.g. SessionProvider)
  Future<void> restoreSession(String token, String username, {String? password}) async {
    _isLoggedIn = true;
    _token = token;
    _username = username;
    if (password != null) _password = password;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await prefs.setString('username', username);
      await prefs.setString('token', token);
    } catch (e) {}

    if (password != null) {
      try {
        await _credentialsService.storeCredentials(username, password);
      } catch (e) {}
    }
    
    // Set global token
    ApiService.setCloudAuthToken(token);
    
    // Fetch profile
    await fetchUserProfile();
    
    notifyListeners();
  }

  /// Fetch user profile/info from API (CloudIOS)
  Future<void> fetchUserProfile() async {
    if (_token == null) {
      print('⚠️ Cannot fetch user profile: No token');
      return;
    }

    try {
      final apiService = ApiService();

      late final Map<String, dynamic> response;
      switch (EnvironmentConfig.currentEnvironment) {
        case Environment.swr:
          response = await apiService.swrSessionInfo(sessionToken: _token!);
          break;
        case Environment.ibsng:
        case Environment.custom:
          // Fallback to generic profile endpoint for non-CloudIOS environments.
          response = await apiService.getUserProfile(_token!);
          break;
        case Environment.cloudios:
          // Flavor may still set environment=cloudios; enforce SWR panel APIs only.
          response = await apiService.swrSessionInfo(sessionToken: _token!);
          break;
      }

      // Log all fields
       response.forEach((key, value) {
        print('  - $key: ${value.runtimeType}');
        if (value is Map || value is List) {
          print('    Value: ${jsonEncode(value)}');
        } else {
          print('    Value: $value');
        }
      });

      // Try to extract and update user info
      Map<String, dynamic>? userData;
      if (response['Data'] is List && (response['Data'] as List).isNotEmpty) {
        userData = response['Data'][0];
      } else if (response['Data'] is Map) {
        userData = response['Data'];
      } else if (response['account'] is Map) {
        userData = Map<String, dynamic>.from(response['account'] as Map);
      }

      if (userData != null) {
        print('✅ Updating user info from profile API...');
        print('📦 User Data Fields:');
        userData.forEach((key, value) {
          print('  - $key: $value');
        });

        // Extract account type from common fields
        final accountType =
            userData['ProfileTitle'] ??
            userData['GroupName'] ??
            userData['plan'] ??
            userData['account_type'] ??
            _user?.accountType ??
            'Basic';

        // Extract data usage from Remained field
        // The Remained field contains remaining data, we need to calculate usage
        double dataUsage = 0.0;
        double dataLimit = 10.0; // Default minimum limit

        final remained = userData['Remained'] ?? userData['remained'];
        final isTrafficBase = userData['IsTrafficBase'] ?? userData['is_traffic_base'];

        if (isTrafficBase == '1' && remained != null) {
          try {
            // Remained is in MB or GB format
            final remainedStr = remained.toString();
            double remainedValue = double.parse(remainedStr);

            // Assume total limit (you might need to adjust this based on ProfileTitle)
            // For now, let's use a reasonable default based on profile
            if (accountType.toLowerCase().contains('premium')) {
              dataLimit = 100.0; // 100GB for premium
            } else if (accountType.toLowerCase().contains('standard')) {
              dataLimit = 50.0; // 50GB for standard
            } else {
              dataLimit = 10.0; // 10GB for basic
            }

            dataUsage = (dataLimit - remainedValue).clamp(0.0, dataLimit);
          } catch (e) {
            print('⚠️ Could not parse Remained: $remained');
            dataUsage = 0.0;
            dataLimit = 10.0;
          }
        }

        // Ensure valid values
        if (dataLimit <= 0) dataLimit = 10.0;
        if (dataUsage < 0) dataUsage = 0.0;
        if (dataUsage > dataLimit) dataUsage = dataLimit;

        // Extract expiration time
        DateTime? subscriptionExpiry;
        final expiryField =
            userData['ExpirationTime'] ??
            userData['ExpireDate'] ??
            userData['expire_date'] ??
            userData['expiry_date'];

        if (expiryField != null && expiryField.toString().isNotEmpty) {
          try {
            // CloudIOS might return date in various formats
            // Common format: "2024-12-31 23:59:59" or "2024-12-31"
            subscriptionExpiry = DateTime.parse(expiryField.toString());
            print('✅ Subscription expires: $subscriptionExpiry');
          } catch (e) {
            print('⚠️ Could not parse ExpirationTime: $expiryField');
          }
        }

        // Check if account is expired
        final expired = userData['Expired'];
        if (expired == 1) {
          print('⚠️ Account is expired!');
        }

        // Parse additional CloudIOS API fields
        int? userId = userData['UserID'];
        String? email = userData['Email']?.toString();
        String? mobile = userData['Mobile']?.toString();
        String? groupName = userData['GroupName']?.toString();
        String? profileTitle = userData['ProfileTitle']?.toString();
        String? remainedTraffic = userData['RemainedTraffic']?.toString();
        int? limitOnlineUser = userData['LimitOnlineUser'];
        String? expireTypeDesc = userData['ExpireTypeDesc']?.toString();
        String? expirePeriodDesc = userData['ExpirePeriodDesc']?.toString();
        String? rateLimit = userData['RateLimit']?.toString();
        int? onlineCount = userData['OnlineCount'];
        String? remainedTime = userData['RemainedTime']?.toString();

        // Parse CreationTime
        DateTime? creationTime;
        final creationTimeField = userData['CreationTime'];
        if (creationTimeField != null &&
            creationTimeField.toString().isNotEmpty) {
          try {
            creationTime = DateTime.parse(creationTimeField.toString());
          } catch (e) {
            print('⚠️ Could not parse CreationTime: $creationTimeField');
          }
        }

        // Parse FirstLogin
        DateTime? firstLogin;
        final firstLoginField = userData['FirstLogin'];
        if (firstLoginField != null && firstLoginField.toString().isNotEmpty) {
          try {
            // CloudIOS format: "2025/10/02 08:09:01"
            String firstLoginStr = firstLoginField.toString();
            if (firstLoginStr.contains('/')) {
              // Convert format from "2025/10/02 08:09:01" to "2025-10-02 08:09:01"
              firstLoginStr = firstLoginStr.replaceAll('/', '-');
            }
            firstLogin = DateTime.parse(firstLoginStr);
          } catch (e) {
            print('⚠️ Could not parse FirstLogin: $firstLoginField');
          }
        }

        await _createOrUpdateUser(
          username: userData['UserName'] ?? _username ?? 'User',
          accountType: accountType,
          dataUsage: dataUsage,
          dataLimit: dataLimit,
          subscriptionExpiry: subscriptionExpiry,
          // CloudIOS/Panel API Fields
          userId: userId,
          email: email,
          mobile: mobile,
          groupName: groupName,
          profileTitle: profileTitle,
          remainedTraffic: remainedTraffic,
          limitOnlineUser: limitOnlineUser,
          expireTypeDesc: expireTypeDesc,
          expirePeriodDesc: expirePeriodDesc,
          creationTime: creationTime,
          firstLogin: firstLogin,
          rateLimit: rateLimit,
          onlineCount: onlineCount,
          remainedTime: remainedTime,
          isTrafficBase: isTrafficBase == true || isTrafficBase == '1',
          expired: expired,
        );

        print('✅ User profile updated successfully');
      }
    } catch (e) {
      print('❌ Error fetching user profile: $e');
    }
  }

  Future<bool> loginWithQR(String token, String username) async {
    try {
      final apiService = ApiService();

      // Make API call using environment-specific configuration
      final response = await apiService.loginWithQR(
        token: token,
        username: username,
      );

      // Handle different response formats for different environments
      String? authToken;
      switch (EnvironmentConfig.currentEnvironment) {
        case Environment.cloudios:
          authToken = (response['Data'] != null)
              ? (response['Data']['Token'] ?? response['Data']['token'])
              : (response['token'] ?? response['access_token']);
          break;
        case Environment.ibsng:
          authToken = response['token'];
          break;
        case Environment.swr:
          authToken = response['auth_token'];
          break;
        case Environment.custom:
          authToken = response['jwt_token'];
          break;
      }

      if (authToken != null) {
        _isLoggedIn = true;
        _username = username;
        _token = authToken;

        // Save to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isLoggedIn', true);
        await prefs.setString('username', username);
        await prefs.setString('token', authToken);

        // Set global token for API service (CloudIOS header 'authorization')
        ApiService.setCloudAuthToken(_token);

        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Track VPN connection attempt (both successful and failed)
  Future<void> onVpnConnectionAttempt({
    String? serverName,
    String? protocol,
  }) async {
    if (_user != null) {
      final now = DateTime.now();

      // Calculate updated analytics for attempt
      final updatedAnalytics = _calculateConnectionAttemptAnalytics(
        user: _user!,
        serverName: serverName,
        protocol: protocol,
        attemptTime: now,
      );

      _user = _user!.copyWith(
        totalConnectionAttempts: updatedAnalytics['totalConnectionAttempts'],
        lastActiveDate: now,
      );
      await _saveUserData();
      notifyListeners();
    }
  }

  // Track VPN connection failure
  Future<void> onVpnConnectionFailed({
    String? serverName,
    String? protocol,
    String? error,
  }) async {
    if (_user != null) {
      final now = DateTime.now();

      _user = _user!.copyWith(
        failedConnections: _user!.failedConnections + 1,
        lastActiveDate: now,
      );
      await _saveUserData();
      notifyListeners();
    }
  }

  // Calculate analytics when connection starts
  Map<String, dynamic> _calculateConnectionStartAnalytics({
    required UserModel user,
    String? serverName,
    String? protocol,
    required DateTime connectionTime,
  }) {
    // Update total connections (successful)
    final totalConnections = user.totalConnections + 1;

    // Update today's connections
    final today = DateTime.now();
    int connectionsToday = user.connectionsToday;
    if (user.lastActiveDate == null ||
        !_isSameDay(user.lastActiveDate!, today)) {
      // Reset daily counter if it's a new day
      connectionsToday = 1;
    } else {
      connectionsToday++;
    }

    // Update this week's connections
    int connectionsThisWeek = user.connectionsThisWeek;
    if (user.lastActiveDate == null ||
        !_isSameWeek(user.lastActiveDate!, today)) {
      // Reset weekly counter if it's a new week
      connectionsThisWeek = 1;
    } else {
      connectionsThisWeek++;
    }

    // Update server usage count
    final serverUsageCount = Map<String, int>.from(user.serverUsageCount);
    if (serverName != null) {
      serverUsageCount[serverName] = (serverUsageCount[serverName] ?? 0) + 1;
    }

    // Update protocol usage count
    final protocolUsageCount = Map<String, int>.from(user.protocolUsageCount);
    if (protocol != null) {
      protocolUsageCount[protocol] = (protocolUsageCount[protocol] ?? 0) + 1;
    }

    return {
      'totalConnections': totalConnections,
      'connectionsToday': connectionsToday,
      'connectionsThisWeek': connectionsThisWeek,
      'serverUsageCount': serverUsageCount,
      'protocolUsageCount': protocolUsageCount,
    };
  }

  // Calculate analytics when connection ends
  Map<String, dynamic> _calculateConnectionEndAnalytics({
    required UserModel user,
    Duration? sessionDuration,
  }) {
    // Update total connection time
    Duration totalConnectionTime = user.totalConnectionTime;
    if (sessionDuration != null) {
      totalConnectionTime = totalConnectionTime + sessionDuration;
    }

    // Update longest connection duration
    Duration? longestConnectionDuration = user.longestConnectionDuration;
    if (sessionDuration != null) {
      if (longestConnectionDuration == null ||
          sessionDuration > longestConnectionDuration) {
        longestConnectionDuration = sessionDuration;
      }
    }

    // Update shortest connection duration
    Duration? shortestConnectionDuration = user.shortestConnectionDuration;
    if (sessionDuration != null) {
      if (shortestConnectionDuration == null ||
          sessionDuration < shortestConnectionDuration) {
        shortestConnectionDuration = sessionDuration;
      }
    }

    // Update daily connection time
    Duration dailyConnectionTime = user.dailyConnectionTime;
    final today = DateTime.now();
    if (user.lastActiveDate == null ||
        !_isSameDay(user.lastActiveDate!, today)) {
      // Reset daily time if it's a new day
      dailyConnectionTime = sessionDuration ?? Duration.zero;
    } else if (sessionDuration != null) {
      dailyConnectionTime = dailyConnectionTime + sessionDuration;
    }

    // Update weekly connection time
    Duration weeklyConnectionTime = user.weeklyConnectionTime;
    if (user.lastActiveDate == null ||
        !_isSameWeek(user.lastActiveDate!, today)) {
      // Reset weekly time if it's a new week
      weeklyConnectionTime = sessionDuration ?? Duration.zero;
    } else if (sessionDuration != null) {
      weeklyConnectionTime = weeklyConnectionTime + sessionDuration;
    }

    // Update favorite server (most used server)
    String? favoriteServer;
    if (user.serverUsageCount.isNotEmpty) {
      String mostUsed = user.serverUsageCount.keys.first;
      int maxCount = user.serverUsageCount.values.first;

      for (final entry in user.serverUsageCount.entries) {
        if (entry.value > maxCount) {
          mostUsed = entry.key;
          maxCount = entry.value;
        }
      }
      favoriteServer = mostUsed;
    }

    return {
      'totalConnectionTime': totalConnectionTime,
      'longestConnectionDuration': longestConnectionDuration,
      'shortestConnectionDuration': shortestConnectionDuration,
      'dailyConnectionTime': dailyConnectionTime,
      'weeklyConnectionTime': weeklyConnectionTime,
      'favoriteServer': favoriteServer,
    };
  }

  // Helper method to check if two dates are on the same day
  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  // Helper method to check if two dates are in the same week
  bool _isSameWeek(DateTime date1, DateTime date2) {
    // Get the start of the week (Monday) for both dates
    final startOfWeek1 = date1.subtract(Duration(days: date1.weekday - 1));
    final startOfWeek2 = date2.subtract(Duration(days: date2.weekday - 1));

    return _isSameDay(startOfWeek1, startOfWeek2);
  }

  // Calculate analytics when connection attempt is made
  Map<String, dynamic> _calculateConnectionAttemptAnalytics({
    required UserModel user,
    String? serverName,
    String? protocol,
    required DateTime attemptTime,
  }) {
    // Update total connection attempts
    final totalConnectionAttempts = user.totalConnectionAttempts + 1;

    return {'totalConnectionAttempts': totalConnectionAttempts};
  }
}

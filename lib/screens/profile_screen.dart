import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/vpn_provider.dart';
import '../l10n/app_localizations.dart';
// import 'store_screen.dart'; // HIDDEN
// import 'credentials_management_screen.dart'; // HIDDEN
// import 'virtual_travel_screen.dart'; // HIDDEN

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  // Theme management
  String _appTheme = 'current';

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final theme = prefs.getString('appTheme') ?? 'current';
    print('🎨 Profile Screen - Loaded theme from SharedPreferences: $theme');
    setState(() {
      _appTheme = theme;
    });
  }

  Future<void> _logout(BuildContext context) async {
    print('🔍 Logout function called');
    final l10n = AppLocalizations.of(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Show confirmation dialog
    print('🔍 Showing logout confirmation dialog');
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            l10n.t('logout'),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          content: Text(
            l10n.t('logout_confirm'),
            style: const TextStyle(color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                l10n.t('cancel'),
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(l10n.t('logout')),
            ),
          ],
        );
      },
    );

    print('🔍 Dialog result: $shouldLogout');
    if (shouldLogout == true) {
      print('🔍 User confirmed logout, calling authProvider.logout()');
      await authProvider.logout();
      print('🔍 Logout completed');
    } else {
      print('🔍 User cancelled logout');
    }
  }

  // HIDDEN - Store navigation
  // void _navigateToStore() {
  //   Navigator.push(
  //     context,
  //     MaterialPageRoute(builder: (context) => const StoreScreen()),
  //   );
  // }

  // HIDDEN - Credentials navigation
  // void _navigateToCredentials() {
  //   Navigator.push(
  //     context,
  //     MaterialPageRoute(
  //       builder: (context) => const CredentialsManagementScreen(),
  //     ),
  //   );
  // }

  // HIDDEN - Virtual Travel navigation
  // void _navigateToVirtualTravel() {
  //   Navigator.push(
  //     context,
  //     MaterialPageRoute(builder: (context) => const VirtualTravelScreen()),
  //   );
  // }

  Color _getVPNStatusColor(bool isConnected) {
    return isConnected ? Colors.green : Colors.red;
  }

  // Helper method to build legend items
  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // Debug: Print current theme
    print('🎨 Profile Screen - Current theme: $_appTheme');

    // For minimal theme, return the minimal content
    if (_appTheme == 'minimal') {
      print('🎨 Profile Screen - Using MINIMAL theme');
      return _buildMinimalProfileContent();
    }

    // For simple theme, return the simple content
    if (_appTheme == 'simple') {
      print('🎨 Profile Screen - Using SIMPLE theme');
      return _buildSimpleProfileContent();
    }

    print('🎨 Profile Screen - Using CURRENT theme (full profile)');

    // For current theme, use the full profile with all features
    return Consumer2<AuthProvider, VPNProvider>(
      builder: (context, authProvider, vpnProvider, child) {
        final user = authProvider.user;

        return Scaffold(
          backgroundColor: Colors.grey.shade50,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            elevation: 0,
            title: Text(
              l10n.t('profile'),
              style: const TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            centerTitle: false,
            iconTheme: const IconThemeData(color: Colors.black87),
            actions: [
              // Refresh button to fetch latest user data from API
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: l10n.t('refresh_user_data'),
                onPressed: () async {
                  print('🔄 Manual refresh triggered');
                  await authProvider.fetchUserProfile();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.t('profile_refreshed')),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.grey.shade50],
              ),
            ),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                const SizedBox(height: 16),

                // Enhanced Account Card
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        Colors.blue.shade50.withOpacity(0.3),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 30,
                        offset: const Offset(0, 15),
                        spreadRadius: -5,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Enhanced Header with Padding
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.blue.shade700,
                              Colors.blue.shade900,
                            ],
                          ),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(24),
                            topRight: Radius.circular(24),
                          ),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                24,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Username - Centered
                                  Text(
                                    user?.username ??
                                        authProvider.username ??
                                        l10n.t('user'),
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // Status Badges - Centered
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: user?.isPremium == true
                                              ? Colors.amber.shade400
                                              : Colors.white.withOpacity(0.95),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              user?.isPremium == true
                                                  ? Icons.stars_rounded
                                                  : Icons
                                                        .person_outline_rounded,
                                              color: user?.isPremium == true
                                                  ? Colors.amber.shade900
                                                  : Colors.blue.shade700,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              user?.accountType ??
                                                  l10n.t('basic'),
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: user?.isPremium == true
                                                    ? Colors.amber.shade900
                                                    : Colors.blue.shade700,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (user?.expired != null)
                                        const SizedBox(width: 8),
                                      if (user?.expired != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: user!.expired == 0
                                                ? Colors.green.shade400
                                                : Colors.red.shade400,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                user.expired == 0
                                                    ? Icons.check_circle_rounded
                                                    : Icons.cancel_rounded,
                                                color: Colors.white,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                user.expired == 0
                                                    ? l10n.t('active')
                                                    : l10n.t('expired'),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Account Details Section - Horizontal Grid
                            if (user?.groupName != null ||
                                user?.remainedTime != null ||
                                user?.limitOnlineUser != null ||
                                user?.firstLogin != null)
                              Container(
                                margin: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.15),
                                    width: 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    // Row 1: Days Left & Devices
                                    Row(
                                      children: [
                                        if (user?.remainedTime != null)
                                          Expanded(
                                            child: _buildCompactInfoCard(
                                              Icons.schedule_rounded,
                                              l10n.t('days_left'),
                                              user!.remainedTime!,
                                            ),
                                          ),
                                        if (user?.remainedTime != null &&
                                            user?.limitOnlineUser != null)
                                          const SizedBox(width: 10),
                                        if (user?.limitOnlineUser != null)
                                          Expanded(
                                            child: _buildCompactInfoCard(
                                              Icons.devices_rounded,
                                              l10n.t('devices'),
                                              '${user?.onlineCount ?? 0}/${user?.limitOnlineUser}',
                                            ),
                                          ),
                                      ],
                                    ),
                                    // Row 2: Group & First Login
                                    if ((user?.remainedTime != null ||
                                            user?.limitOnlineUser != null) &&
                                        (user?.groupName != null ||
                                            user?.firstLogin != null))
                                      const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        if (user?.groupName != null)
                                          Expanded(
                                            child: _buildCompactInfoCard(
                                              Icons.workspaces_rounded,
                                              l10n.t('group'),
                                              user!.groupName!,
                                            ),
                                          ),
                                        if (user?.groupName != null &&
                                            user?.firstLogin != null)
                                          const SizedBox(width: 10),
                                        if (user?.firstLogin != null)
                                          Expanded(
                                            child: _buildCompactInfoCard(
                                              Icons.calendar_today_rounded,
                                              l10n.t('first_login'),
                                              _formatShortDate(
                                                user!.firstLogin!,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Metrics Section with Padding
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Account Metrics Grid
                            Column(
                              children: [
                                // Row 1: Data Usage (if traffic-based)
                                if (user?.isTrafficBase == true)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildMetricCard(
                                          l10n.t('data_used'),
                                          '${(user?.dataUsagePercentage ?? 0).toStringAsFixed(0)}%',
                                          Icons.data_usage,
                                          _getDataUsageColor(
                                            user?.dataUsagePercentage ?? 0,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (user?.isTrafficBase == true)
                                  const SizedBox(height: 12),

                                // Row 2: Traffic Left (if traffic-based), Rate Limit
                                Row(
                                  children: [
                                    // Show Traffic Left only if account is traffic-based
                                    if (user?.remainedTraffic != null &&
                                        user?.isTrafficBase == true)
                                      Expanded(
                                        child: _buildMetricCard(
                                          l10n.t('traffic_left'),
                                          user!.remainedTraffic!,
                                          Icons.cloud_download,
                                          Colors.cyan.shade600,
                                        ),
                                      ),
                                    if (user?.remainedTraffic != null &&
                                        user?.isTrafficBase == true &&
                                        user?.rateLimit != null &&
                                        user!.rateLimit!.isNotEmpty &&
                                        user.rateLimit != '/')
                                      const SizedBox(width: 12),
                                    if (user?.rateLimit != null &&
                                        user!.rateLimit!.isNotEmpty &&
                                        user.rateLimit != '/')
                                      Expanded(
                                        child: _buildMetricCard(
                                          l10n.t('rate_limit'),
                                          user.rateLimit!,
                                          Icons.speed,
                                          Colors.pink.shade600,
                                        ),
                                      ),
                                  ],
                                ),

                                // Row 3: Expiration Date
                                if (user?.subscriptionExpiry != null)
                                  const SizedBox(height: 12),
                                if (user?.subscriptionExpiry != null)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildMetricCard(
                                          l10n.t('expires_on'),
                                          _formatShortDate(
                                            user!.subscriptionExpiry!,
                                          ),
                                          Icons.calendar_today,
                                          user.isSubscriptionExpired == true
                                              ? Colors.red.shade600
                                              : user.isSubscriptionExpiringSoon ==
                                                    true
                                              ? Colors.orange.shade600
                                              : Colors.green.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Security Dashboard
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('security_dashboard'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.t('vpn_status'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  vpnProvider.isConnected
                                      ? l10n.t('protected')
                                      : l10n.t('disconnected'),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: _getVPNStatusColor(
                                      vpnProvider.isConnected,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.t('current_connection'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Consumer<AuthProvider>(
                                  builder: (context, authProvider, child) {
                                    final user = authProvider.user;
                                    final isConnected = vpnProvider.isConnected;

                                    String displayText;
                                    Color textColor;

                                    if (isConnected) {
                                      if (user?.connectionStartTime != null) {
                                        displayText = user!
                                            .getCurrentConnectionDuration();
                                        textColor = Colors.green.shade700;
                                      } else {
                                        displayText = l10n.t(
                                          'connected_initializing',
                                        );
                                        textColor = Colors.orange.shade700;
                                      }
                                    } else {
                                      displayText = l10n.t('not_connected');
                                      textColor = Colors.black87;
                                    }

                                    return Text(
                                      displayText,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      // Connection Summary Cards
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.t('total_sessions'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.blue.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${user?.totalConnections ?? 0}',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue.shade800,
                                    ),
                                  ),
                                  Text(
                                    l10n.t('real_time'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.blue.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.green.shade200,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.t('session_duration'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    vpnProvider.isConnected
                                        ? (user?.connectionStartTime != null
                                              ? user!
                                                    .getCurrentConnectionDuration()
                                              : l10n.t('starting'))
                                        : '0h 0m',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                  Text(
                                    l10n.t('live_tracking'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // VPN Statistics Section with Gamification
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header with Level Badge
                      Row(
                        children: [
                          Text(
                            l10n.t('analytics_dashboard'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const Spacer(),
                          _buildLevelBadge(user),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // XP Progress Bar
                      _buildXPProgressBar(user),
                      const SizedBox(height: 16),
                      // Achievement Badges Row
                      _buildAchievementBadges(user),
                      const SizedBox(height: 16),
                      // Statistics Cards Grid
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.2,
                        children: [
                          _buildGameStatCard(
                            l10n.t('total_sessions'),
                            '${user?.totalConnections ?? 0}',
                            Icons.timeline,
                            Colors.blue.shade600,
                            _getSessionAchievement(user?.totalConnections ?? 0),
                          ),
                          _buildGameStatCard(
                            l10n.t('total_time'),
                            user?.formattedTotalConnectionTime ?? '0h 0m',
                            Icons.access_time,
                            Colors.green.shade600,
                            _getTimeAchievement(
                              user != null
                                  ? user.totalConnectionTime.inHours.toInt()
                                  : 0,
                            ),
                          ),
                          _buildGameStatCard(
                            l10n.t('last_server'),
                            user?.lastConnectedServer ?? l10n.t('none'),
                            Icons.dns,
                            Colors.purple.shade600,
                            null,
                          ),
                          _buildGameStatCard(
                            l10n.t('last_protocol'),
                            user?.lastConnectedProtocol ?? l10n.t('none'),
                            Icons.security,
                            Colors.orange.shade600,
                            null,
                          ),
                          _buildGameStatCard(
                            l10n.t('success_rate'),
                            user?.formattedConnectionSuccessRate ?? '0%',
                            Icons.check_circle,
                            Colors.teal.shade600,
                            _getSuccessRateAchievement(
                              user?.connectionSuccessRate ?? 0.0,
                            ),
                          ),
                          _buildGameStatCard(
                            l10n.t('failed_attempts'),
                            '${user?.failedConnections ?? 0}',
                            Icons.error_outline,
                            Colors.red.shade600,
                            null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      // Connection History Chart
                      Container(
                        height: 300,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  l10n.t('connection_history'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.green.shade200,
                                    ),
                                  ),
                                  child: Text(
                                    l10n.t('live_data'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // Simple legend
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildLegendItem(
                                  l10n.t('connected_time'),
                                  Colors.blue.shade600,
                                ),
                                const SizedBox(width: 16),
                                _buildLegendItem(
                                  l10n.t('current_session'),
                                  Colors.green.shade600,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Expanded(child: _buildConnectionChart()),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // System Status
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('system_status'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // HIDDEN - Virtual Travel
                      // _buildActionTile(
                      //   'Virtual Travel',
                      //   'Explore countries and collect passport stamps',
                      //   Icons.flight_takeoff,
                      //   onTap: _navigateToVirtualTravel,
                      // ),
                      // HIDDEN - Store
                      // _buildActionTile(
                      //   'Store',
                      //   'Upgrade to premium for unlimited access',
                      //   Icons.store,
                      //   onTap: _navigateToStore,
                      // ),
                      // HIDDEN - Credentials Management
                      // _buildActionTile(
                      //   'Credentials Management',
                      //   'Manage your VPN credentials and settings',
                      //   Icons.vpn_key,
                      //   onTap: _navigateToCredentials,
                      // ),
                      _buildActionTile(
                        l10n.t('logout'),
                        l10n.t('logout_desc'),
                        Icons.logout,
                        onTap: () => _logout(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionTile(
    String title,
    String subtitle,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade100, width: 1),
        ),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.grey.shade700, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: Colors.grey.shade400,
          size: 20,
        ),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      ),
    );
  }

  Widget _buildConnectionChart() {
    final vpnProvider = Provider.of<VPNProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    // Real chart - show only actual data, no fake data
    final chartData = List.generate(7, (index) {
      double hours = 0;

      if (index == 6) {
        // Today - show current session if connected
        if (vpnProvider.isConnected && user?.connectionStartTime != null) {
          final duration = DateTime.now().difference(
            user!.connectionStartTime!,
          );
          hours = duration.inMinutes / 60.0;
        }
        // Add any completed sessions today from dailyConnectionTime
        if (user?.dailyConnectionTime != null) {
          hours += user!.dailyConnectionTime.inMinutes / 60.0;
        }
      } else if (index == 5) {
        // Yesterday - show real data if available
        if (user?.lastConnectionDuration != null &&
            user?.lastConnectionTime != null) {
          final lastConnectionDate = user!.lastConnectionTime!;
          final yesterday = DateTime.now().subtract(const Duration(days: 1));
          // Check if last connection was yesterday
          if (lastConnectionDate.year == yesterday.year &&
              lastConnectionDate.month == yesterday.month &&
              lastConnectionDate.day == yesterday.day) {
            hours = user.lastConnectionDuration!.inMinutes / 60.0;
          }
        }
      }
      // For other days (0-4): show 0 unless we have real historical data
      // No fake data - only show real connection times

      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: hours,
            color: index == 6
                ? (vpnProvider.isConnected
                      ? Colors.green.shade600
                      : Colors.blue.shade600)
                : Colors.blue.shade400,
            width: 16,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      );
    });

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 8,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final days = [
                l10n.t('mon'),
                l10n.t('tue'),
                l10n.t('wed'),
                l10n.t('thu'),
                l10n.t('fri'),
                l10n.t('sat'),
                l10n.t('sun'),
              ];
              final dayName = days[group.x.toInt()];
              final hours = rod.toY.toInt();
              final minutes = ((rod.toY - hours) * 60).toInt();

              return BarTooltipItem(
                '$dayName\n${hours}h ${minutes}m',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                return Text(
                  days[value.toInt()],
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (double value, TitleMeta meta) {
                return Text(
                  '${value.toInt()}h',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                    fontSize: 10,
                  ),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: chartData,
        gridData: const FlGridData(show: false),
      ),
    );
  }

  // 🎮 Gamification Helper Methods

  /// Build level badge based on user stats
  Widget _buildLevelBadge(user) {
    final level = _calculateUserLevel(user);
    final levelInfo = _getLevelInfo(level);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [levelInfo['color'], levelInfo['color'].withOpacity(0.7)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: levelInfo['color'].withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(levelInfo['icon'], color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            'LV.$level',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// Build XP progress bar
  Widget _buildXPProgressBar(user) {
    final level = _calculateUserLevel(user);
    final currentXP = _calculateXP(user);
    final nextLevelXP = _getXPForLevel(level + 1);
    final currentLevelXP = _getXPForLevel(level);
    final progress =
        (currentXP - currentLevelXP) / (nextLevelXP - currentLevelXP);
    final levelInfo = _getLevelInfo(level);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              levelInfo['title'],
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: levelInfo['color'],
              ),
            ),
            Text(
              '${currentXP - currentLevelXP}/${nextLevelXP - currentLevelXP} XP',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 8,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(4),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    levelInfo['color'],
                    levelInfo['color'].withOpacity(0.7),
                  ],
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Calculate user level based on stats
  int _calculateUserLevel(user) {
    final xp = _calculateXP(user);
    if (xp >= 10000) return 5; // Legend
    if (xp >= 5000) return 4; // Master
    if (xp >= 2000) return 3; // Expert
    if (xp >= 500) return 2; // Guardian
    return 1; // Rookie
  }

  /// Calculate total XP from user activities
  int _calculateXP(user) {
    if (user == null) return 0;

    int xp = 0;
    // XP from connections (10 XP per connection)
    final connections = (user.totalConnections ?? 0) as int;
    xp += connections * 10;
    // XP from connection time (1 XP per hour)
    final num hoursNum = user.totalConnectionTime?.inHours ?? 0;
    xp += hoursNum.toInt();
    // XP from success rate (bonus for high success rate)
    final successRate = user.connectionSuccessRate ?? 0.0;
    if (successRate > 0.9) {
      xp += 500; // 90%+ success rate bonus
    } else if (successRate > 0.8)
      xp += 200; // 80%+ success rate bonus
    // XP from different servers (exploration bonus)
    final serverCount = (user.serverUsageCount?.length ?? 0) as int;
    xp += serverCount * 50;

    return xp;
  }

  /// Get XP required for specific level
  int _getXPForLevel(int level) {
    switch (level) {
      case 1:
        return 0;
      case 2:
        return 500;
      case 3:
        return 2000;
      case 4:
        return 5000;
      case 5:
        return 10000;
      default:
        return 20000;
    }
  }

  /// Get level information (title, color, icon)
  Map<String, dynamic> _getLevelInfo(int level) {
    switch (level) {
      case 1:
        return {
          'title': l10n.t('privacy_rookie'),
          'color': Colors.grey.shade600,
          'icon': Icons.shield_outlined,
        };
      case 2:
        return {
          'title': l10n.t('vpn_guardian'),
          'color': Colors.blue.shade600,
          'icon': Icons.security,
        };
      case 3:
        return {
          'title': l10n.t('privacy_expert'),
          'color': Colors.purple.shade600,
          'icon': Icons.verified_user,
        };
      case 4:
        return {
          'title': l10n.t('security_master'),
          'color': Colors.orange.shade600,
          'icon': Icons.military_tech,
        };
      case 5:
        return {
          'title': l10n.t('privacy_legend'),
          'color': Colors.amber.shade600,
          'icon': Icons.emoji_events,
        };
      default:
        return {
          'title': l10n.t('ultimate_guardian'),
          'color': Colors.red.shade600,
          'icon': Icons.workspace_premium,
        };
    }
  }

  /// Build achievement badges row
  Widget _buildAchievementBadges(user) {
    final achievements = _getUnlockedAchievements(user);

    return SizedBox(
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: achievements.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final achievement = achievements[index];
          return _buildAchievementBadge(
            achievement['title'],
            achievement['icon'],
            achievement['color'],
            achievement['unlocked'],
          );
        },
      ),
    );
  }

  /// Build individual achievement badge
  Widget _buildAchievementBadge(
    String title,
    IconData icon,
    Color color,
    bool unlocked,
  ) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: unlocked ? color : Colors.grey.shade300,
        shape: BoxShape.circle,
        boxShadow: unlocked
            ? [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Icon(
        icon,
        color: unlocked ? Colors.white : Colors.grey.shade500,
        size: 24,
      ),
    );
  }

  /// Build enhanced stat card with achievements
  Widget _buildGameStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    Map<String, dynamic>? achievement,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const Spacer(),
              if (achievement != null)
                Icon(
                  achievement['icon'],
                  color: achievement['color'],
                  size: 16,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (achievement != null)
            Text(
              achievement['title'],
              style: TextStyle(
                fontSize: 8,
                color: achievement['color'],
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  /// Get unlocked achievements
  List<Map<String, dynamic>> _getUnlockedAchievements(user) {
    final achievements = <Map<String, dynamic>>[];

    // First Connection Achievement
    achievements.add({
      'title': l10n.t('first_steps'),
      'icon': Icons.play_arrow,
      'color': Colors.green.shade600,
      'unlocked': (user?.totalConnections ?? 0) >= 1,
    });

    // 10 Connections Achievement
    achievements.add({
      'title': l10n.t('getting_started'),
      'icon': Icons.trending_up,
      'color': Colors.blue.shade600,
      'unlocked': (user?.totalConnections ?? 0) >= 10,
    });

    // 100 Connections Achievement
    achievements.add({
      'title': l10n.t('veteran_user'),
      'icon': Icons.star,
      'color': Colors.purple.shade600,
      'unlocked': (user?.totalConnections ?? 0) >= 100,
    });

    // High Success Rate Achievement
    achievements.add({
      'title': l10n.t('reliable'),
      'icon': Icons.verified,
      'color': Colors.teal.shade600,
      'unlocked': (user?.connectionSuccessRate ?? 0.0) >= 0.9,
    });

    // Long Session Achievement
    achievements.add({
      'title': l10n.t('marathon'),
      'icon': Icons.timer,
      'color': Colors.orange.shade600,
      'unlocked': (user?.longestConnectionDuration?.inHours ?? 0) >= 8,
    });

    // Travel Achievement
    final visitedCountries = _getVisitedCountriesCount(user);
    achievements.add({
      'title': l10n.t('world_explorer'),
      'icon': Icons.flight_takeoff,
      'color': Colors.indigo.shade600,
      'unlocked': visitedCountries >= 3,
    });

    return achievements;
  }

  /// Get session count achievement
  Map<String, dynamic>? _getSessionAchievement(int sessions) {
    if (sessions >= 100) {
      return {
        'title': l10n.t('century_club'),
        'icon': Icons.emoji_events,
        'color': Colors.amber.shade600,
      };
    } else if (sessions >= 50) {
      return {
        'title': l10n.t('half_century'),
        'icon': Icons.star,
        'color': Colors.purple.shade600,
      };
    } else if (sessions >= 10) {
      return {
        'title': l10n.t('regular_user'),
        'icon': Icons.trending_up,
        'color': Colors.blue.shade600,
      };
    }
    return null;
  }

  /// Get time-based achievement
  Map<String, dynamic>? _getTimeAchievement(int hours) {
    if (hours >= 100) {
      return {
        'title': l10n.t('time_master'),
        'icon': Icons.access_time_filled,
        'color': Colors.amber.shade600,
      };
    } else if (hours >= 24) {
      return {
        'title': l10n.t('day_warrior'),
        'icon': Icons.schedule,
        'color': Colors.orange.shade600,
      };
    } else if (hours >= 8) {
      return {
        'title': l10n.t('work_day'),
        'icon': Icons.timer,
        'color': Colors.blue.shade600,
      };
    }
    return null;
  }

  /// Get success rate achievement
  Map<String, dynamic>? _getSuccessRateAchievement(double rate) {
    if (rate >= 0.95) {
      return {
        'title': l10n.t('perfectionist'),
        'icon': Icons.diamond,
        'color': Colors.amber.shade600,
      };
    } else if (rate >= 0.9) {
      return {
        'title': l10n.t('reliable'),
        'icon': Icons.verified,
        'color': Colors.teal.shade600,
      };
    } else if (rate >= 0.8) {
      return {
        'title': l10n.t('consistent'),
        'icon': Icons.check_circle,
        'color': Colors.green.shade600,
      };
    }
    return null;
  }

  /// Get visited countries count for travel achievement
  int _getVisitedCountriesCount(user) {
    if (user?.serverUsageCount == null) return 0;
    return user.serverUsageCount.keys
        .map((server) => _getCountryFromServer(server))
        .toSet()
        .length;
  }

  /// Get country code from server name for travel system
  String _getCountryFromServer(String serverName) {
    // Extract country code from server name (e.g., "US-NewYork" -> "US")
    if (serverName.contains('-')) {
      return serverName.split('-').first;
    }

    // Map common server names to country codes
    final serverCountryMap = {
      'United States': 'US',
      'United Kingdom': 'UK',
      'Germany': 'DE',
      'France': 'FR',
      'Japan': 'JP',
      'Canada': 'CA',
      'Australia': 'AU',
      'Netherlands': 'NL',
      'Singapore': 'SG',
      'Sweden': 'SE',
    };

    return serverCountryMap[serverName] ?? l10n.t('us');
  }

  /// Build enhanced metric card widget
  Widget _buildMetricCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withOpacity(0.08), color.withOpacity(0.03)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Get data usage color based on percentage
  Color _getDataUsageColor(double percentage) {
    if (percentage >= 90) return Colors.red.shade600;
    if (percentage >= 70) return Colors.orange.shade600;
    if (percentage >= 50) return Colors.amber.shade600;
    return Colors.green.shade600;
  }

  /// Format date to short readable format
  String _formatShortDate(DateTime date) {
    final months = [
      l10n.t('jan'),
      l10n.t('feb'),
      l10n.t('mar'),
      l10n.t('apr'),
      l10n.t('may'),
      l10n.t('jun'),
      l10n.t('jul'),
      l10n.t('aug'),
      l10n.t('sep'),
      l10n.t('oct'),
      l10n.t('nov'),
      l10n.t('dec'),
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Build compact info card for horizontal grid
  Widget _buildCompactInfoCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white.withOpacity(0.9), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.white,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ),
    );
  }

  // ========== MINIMAL THEME PROFILE WIDGETS ==========

  /// Show minimal profile dialog
  void _showMinimalProfile() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 22),
                      color: Colors.grey.shade700,
                    ),
                    Text(
                      l10n.t('profile'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              // Profile Content
              Expanded(child: _buildMinimalProfileContent()),
            ],
          ),
        ),
      ),
    );
  }

  /// Build minimal profile content
  Widget _buildMinimalProfileContent() {
    return Consumer2<AuthProvider, VPNProvider>(
      builder: (context, authProvider, vpnProvider, child) {
        final l10n = AppLocalizations.of(context);
        final user = authProvider.user;
        final username = user?.username ?? authProvider.username ?? 'User';
        final accountType = user?.accountType ?? l10n.t('basic');
        final isPremium = user?.isPremium ?? false;

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            elevation: 0,
            title: Text(
              l10n.t('profile'),
              style: const TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            centerTitle: false,
            iconTheme: const IconThemeData(color: Colors.black87),
            actions: [
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
                tooltip: l10n.t('close'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              // User Info
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.blue.shade600,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      username,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isPremium
                            ? Colors.amber.shade100
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        accountType,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isPremium
                              ? Colors.amber.shade800
                              : Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Quick Stats
              Row(
                children: [
                  Expanded(
                    child: _buildMinimalStatCard(
                      l10n.t('sessions'),
                      '${user?.totalConnections ?? 0}',
                      Icons.timeline,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMinimalStatCard(
                      l10n.t('time'),
                      user?.formattedTotalConnectionTime ?? '0h',
                      Icons.access_time,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildMinimalStatCard(
                      l10n.t('days_left'),
                      user?.remainedTime ?? '-',
                      Icons.calendar_today,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMinimalStatCard(
                      l10n.t('status'),
                      vpnProvider.isConnected
                          ? l10n.t('online')
                          : l10n.t('offline'),
                      Icons.vpn_lock,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Logout Button
              ElevatedButton.icon(
                onPressed: () async {
                  await authProvider.logout();
                  if (mounted) {
                    Navigator.of(context).pushReplacementNamed('/login');
                  }
                },
                icon: const Icon(Icons.logout, size: 18),
                label: Text(
                  l10n.t('logout'),
                  style: const TextStyle(fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Build minimal stat card
  Widget _buildMinimalStatCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.blue.shade600, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ========== SIMPLE THEME PROFILE WIDGETS ==========

  /// Build simple profile content
  Widget _buildSimpleProfileContent() {
    return Consumer2<AuthProvider, VPNProvider>(
      builder: (context, authProvider, vpnProvider, child) {
        final l10n = AppLocalizations.of(context);
        final user = authProvider.user;

        return Scaffold(
          backgroundColor: Colors.grey.shade900,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: Text(
              l10n.t('profile'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
            centerTitle: false,
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
                tooltip: l10n.t('close'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // User Info Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.blue.shade400,
                            Colors.purple.shade400,
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.username ?? authProvider.username ?? 'User',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: user?.isPremium == true
                                  ? Colors.amber.shade600.withOpacity(0.2)
                                  : Colors.grey.shade600.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: user?.isPremium == true
                                    ? Colors.amber.shade400.withOpacity(0.3)
                                    : Colors.grey.shade400.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              user?.isPremium == true
                                  ? l10n.t('premium_user')
                                  : l10n.t('basic_user'),
                              style: TextStyle(
                                fontSize: 10,
                                color: user?.isPremium == true
                                    ? Colors.amber.shade300
                                    : Colors.grey.shade300,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: vpnProvider.isConnected
                            ? Colors.green.withOpacity(0.2)
                            : Colors.red.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: vpnProvider.isConnected
                              ? Colors.green.withOpacity(0.3)
                              : Colors.red.withOpacity(0.3),
                        ),
                      ),
                      child: Icon(
                        vpnProvider.isConnected
                            ? Icons.vpn_lock
                            : Icons.vpn_lock_outlined,
                        color: vpnProvider.isConnected
                            ? Colors.green.shade300
                            : Colors.red.shade300,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // VPN Status Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('vpn_status'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSimpleStatCard(
                            l10n.t('status'),
                            vpnProvider.isConnected
                                ? l10n.t('connected')
                                : l10n.t('disconnected'),
                            Icons.vpn_lock,
                            vpnProvider.isConnected
                                ? Colors.green.shade600
                                : Colors.red.shade600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSimpleStatCard(
                            l10n.t('sessions'),
                            '${user?.totalConnections ?? 0}',
                            Icons.timeline,
                            Colors.blue.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSimpleStatCard(
                            l10n.t('total_time'),
                            user?.formattedTotalConnectionTime ?? '0h 0m',
                            Icons.access_time,
                            Colors.purple.shade600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSimpleStatCard(
                            l10n.t('success_rate'),
                            user?.formattedConnectionSuccessRate ?? '0%',
                            Icons.check_circle,
                            Colors.teal.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Logout Button
              _buildSimpleActionButton(
                l10n.t('logout'),
                Icons.logout,
                Colors.red.shade600,
                () async {
                  final authProvider = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  );
                  await authProvider.logout();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// Build simple stat card
  Widget _buildSimpleStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color.withOpacity(0.8),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Build simple action button
  Widget _buildSimpleActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

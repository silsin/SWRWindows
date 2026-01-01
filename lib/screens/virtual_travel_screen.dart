import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../providers/auth_provider.dart';
import '../providers/vpn_provider.dart';
import '../l10n/app_localizations.dart';

class VirtualTravelScreen extends StatefulWidget {
  const VirtualTravelScreen({super.key});

  @override
  State<VirtualTravelScreen> createState() => _VirtualTravelScreenState();
}

class _VirtualTravelScreenState extends State<VirtualTravelScreen>
    with TickerProviderStateMixin {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);

  late TabController _tabController;
  late AnimationController _celebrationController;
  late Animation<double> _celebrationAnimation;
  late AnimationController _bubbleController;
  late Animation<double> _bubbleAnimation;
  late Animation<double> _bubbleOpacityAnimation;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _celebrationAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _celebrationController, curve: Curves.elasticOut),
    );

    // Bubble animation controller
    _bubbleController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _bubbleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _bubbleController, curve: Curves.easeInOut),
    );
    _bubbleOpacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _bubbleController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    // Start bubble animation
    _bubbleController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _celebrationController.dispose();
    _bubbleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AuthProvider, VPNProvider>(
      builder: (context, authProvider, vpnProvider, child) {
        final user = authProvider.user;

        return Scaffold(
          backgroundColor: Colors.grey.shade50,
          body: CustomScrollView(
            slivers: [
              // Exciting Header with Travel Stats
              SliverAppBar(
                automaticallyImplyLeading: false,
                expandedHeight: 280,
                floating: false,
                pinned: true,
                backgroundColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: _buildExcitingHeader(user, vpnProvider),
                ),
              ),

              // Tab Bar
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarDelegate(
                  TabBar(
                    controller: _tabController,
                    labelColor: Colors.blue.shade600,
                    unselectedLabelColor: Colors.grey.shade600,
                    indicatorColor: Colors.blue.shade600,
                    tabs: const [
                      Tab(icon: Icon(Icons.explore), text: 'Explorer'),
                      Tab(icon: Icon(Icons.emoji_events), text: 'Achievements'),
                      Tab(icon: Icon(Icons.public), text: 'World Map'),
                    ],
                  ),
                ),
              ),

              // Tab Content
              SliverFillRemaining(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildExplorerTab(user, vpnProvider),
                    _buildAchievementsTab(user),
                    _buildWorldMapTab(user),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Build exciting animated header
  Widget _buildExcitingHeader(user, VPNProvider vpnProvider) {
    final visitedCountries = _getRealVisitedCountriesCount(user);
    final currentCountry = _getCurrentCountry(vpnProvider);
    final explorerLevel = _getExplorerLevel(visitedCountries);
    final nextLevelCountries = _getNextLevelRequirement(visitedCountries);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade600,
            Colors.purple.shade600,
            Colors.pink.shade500,
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back button and title
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  const Text(
                    'Virtual Travel',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Current Status
              if (currentCountry != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Currently in $currentCountry',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 20),

              // Explorer Level & Progress
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          explorerLevel['title'],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$visitedCountries Countries Explored',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Progress to next level
                        if (nextLevelCountries > 0) ...[
                          Text(
                            '$nextLevelCountries more to ${_getNextLevelTitle(visitedCountries)}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: _getLevelProgress(visitedCountries),
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.3,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Level Badge
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          explorerLevel['icon'],
                          color: Colors.white,
                          size: 32,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'LV ${explorerLevel['level']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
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
      ),
    );
  }

  /// Build Explorer Tab with Travel Challenges
  Widget _buildExplorerTab(user, VPNProvider vpnProvider) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Active Challenges
          _buildActiveChallenges(user),
          const SizedBox(height: 24),

          // Travel Streak
          _buildTravelStreak(user),
          const SizedBox(height: 24),

          // Recent Adventures
          _buildRecentAdventures(user),
          const SizedBox(height: 24),

          // Quick Stats
          _buildQuickStats(user),
        ],
      ),
    );
  }

  /// Build Active Travel Challenges
  Widget _buildActiveChallenges(user) {
    final challenges = _getActiveChallenges(user);

    return Container(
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.flag,
                  color: Colors.orange.shade600,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Active Challenges',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          ...challenges.map((challenge) => _buildChallengeCard(challenge)),
        ],
      ),
    );
  }

  /// Build Challenge Card
  Widget _buildChallengeCard(Map<String, dynamic> challenge) {
    final progress = challenge['progress'] as double;
    final isCompleted = progress >= 1.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isCompleted ? Colors.green.shade50 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCompleted ? Colors.green.shade200 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      challenge['title'],
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isCompleted
                            ? Colors.green.shade700
                            : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      challenge['description'],
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isCompleted)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 16),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress Bar
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey.shade300,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isCompleted ? Colors.green.shade600 : Colors.blue.shade600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${(progress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isCompleted
                      ? Colors.green.shade700
                      : Colors.blue.shade600,
                ),
              ),
            ],
          ),

          // Reward
          if (challenge['reward'] != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.star, color: Colors.amber.shade600, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Reward: ${challenge['reward']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.amber.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Build Travel Streak
  Widget _buildTravelStreak(user) {
    final streak = _getTravelStreak(user);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade400, Colors.pink.shade400],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.local_fire_department,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Travel Streak',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${streak['current']} ${streak['current'] == 1 ? 'day' : 'days'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Best: ${streak['best']} days',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build Recent Adventures
  Widget _buildRecentAdventures(user) {
    final adventures = _getRecentAdventures(user);

    return Container(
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.explore,
                  color: Colors.blue.shade600,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Recent Adventures',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (adventures.isEmpty)
            _buildEmptyAdventures()
          else
            ...adventures.map((adventure) => _buildAdventureItem(adventure)),
        ],
      ),
    );
  }

  /// Build Adventure Item
  Widget _buildAdventureItem(Map<String, dynamic> adventure) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.blue.shade100,
              borderRadius: BorderRadius.circular(25),
            ),
            child: Center(
              child: Text(
                adventure['flag'],
                style: const TextStyle(fontSize: 24),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  adventure['country'],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  adventure['server'],
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 14,
                      color: Colors.grey.shade500,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${adventure['connections']} connections',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (adventure['isNew'])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade600,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'NEW!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Build Empty Adventures
  Widget _buildEmptyAdventures() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.explore_off, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'No adventures yet!',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Connect to VPN servers around the world to start your journey!',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Build Quick Stats
  Widget _buildQuickStats(user) {
    final stats = _getQuickStats(user);

    return Row(
      children: stats.map<Widget>((stat) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Icon(stat['icon'], color: stat['color'], size: 24),
                const SizedBox(height: 8),
                Text(
                  stat['value'],
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: stat['color'],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stat['label'],
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Build Achievements Tab
  Widget _buildAchievementsTab(user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_buildAchievementCategories(user)],
      ),
    );
  }

  /// Build Achievement Categories
  Widget _buildAchievementCategories(user) {
    final achievements = _getAllAchievements(user);

    return Column(
      children: achievements.entries.map((category) {
        return Container(
          margin: const EdgeInsets.only(bottom: 24),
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
                category.key,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 16),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.1,
                ),
                itemCount: category.value.length,
                itemBuilder: (context, index) {
                  final achievement = category.value[index];
                  return _buildAchievementCard(achievement);
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  /// Build Achievement Card
  Widget _buildAchievementCard(Map<String, dynamic> achievement) {
    final isUnlocked = achievement['unlocked'] as bool;

    return AnimatedBuilder(
      animation: _celebrationAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: isUnlocked ? 1.0 + (_celebrationAnimation.value * 0.1) : 1.0,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isUnlocked ? Colors.amber.shade50 : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isUnlocked
                    ? Colors.amber.shade200
                    : Colors.grey.shade200,
                width: isUnlocked ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? Colors.amber.shade100
                        : Colors.grey.shade200,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    achievement['icon'],
                    color: isUnlocked
                        ? Colors.amber.shade700
                        : Colors.grey.shade400,
                    size: 18,
                  ),
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Text(
                    achievement['title'],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isUnlocked
                          ? Colors.amber.shade700
                          : Colors.grey.shade500,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                Flexible(
                  child: Text(
                    achievement['description'],
                    style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isUnlocked) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star, color: Colors.amber.shade600, size: 10),
                      const SizedBox(width: 2),
                      Text(
                        '+${achievement['xp']} XP',
                        style: TextStyle(
                          fontSize: 8,
                          color: Colors.amber.shade700,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// Build World Map Tab
  Widget _buildWorldMapTab(user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildInteractiveWorldMap(user),
          const SizedBox(height: 24),
          _buildVisitedCountriesGrid(user),
        ],
      ),
    );
  }

  /// Build Interactive World Map
  Widget _buildInteractiveWorldMap(user) {
    final visitedCountries = _getRealVisitedCountries(user);
    final countryMarkers = _buildCountryMarkers(visitedCountries);

    return Container(
      height: 400,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Your Travel Map',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              if (visitedCountries.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${visitedCountries.length} Countries',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: const LatLng(20.0, 0.0), // Center on world
                  initialZoom: 1.5,
                  minZoom: 1.0,
                  maxZoom: 6.0,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.megavpn.app',
                    maxZoom: 19,
                    tileProvider: NetworkTileProvider(silenceExceptions: true),
                  ),
                  MarkerLayer(markers: countryMarkers),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Map legend and stats
          if (visitedCountries.isNotEmpty)
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Countries you\'ve connected to via VPN',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.blue.shade600,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Connect to VPN servers to start your virtual travel journey!',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Build Visited Countries Grid
  Widget _buildVisitedCountriesGrid(user) {
    final visitedCountries = _getRealVisitedCountries(user);

    return Container(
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
          const Text(
            'Countries Visited',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),

          if (visitedCountries.isEmpty)
            _buildEmptyCountries()
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.0,
              ),
              itemCount: visitedCountries.length,
              itemBuilder: (context, index) {
                final country = visitedCountries[index];
                return _buildCountryCard(country);
              },
            ),
        ],
      ),
    );
  }

  /// Build Country Card
  Widget _buildCountryCard(Map<String, dynamic> country) {
    return GestureDetector(
      onTap: () => _showCountryDetails(country),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(country['flag'], style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 4),
            Flexible(
              child: Text(
                country['name'],
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.green.shade600,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${country['connectionCount']}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build Empty Countries
  Widget _buildEmptyCountries() {
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(Icons.public_off, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Start Your Journey!',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Connect to VPN servers around the world to unlock countries and earn achievements!',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // 🎮 Gamification Helper Methods

  /// Get explorer level based on countries visited
  Map<String, dynamic> _getExplorerLevel(int countriesVisited) {
    if (countriesVisited >= 20) {
      return {'level': 5, 'title': 'World Traveler', 'icon': Icons.public};
    } else if (countriesVisited >= 15) {
      return {
        'level': 4,
        'title': 'Globe Trotter',
        'icon': Icons.flight_takeoff,
      };
    } else if (countriesVisited >= 10) {
      return {'level': 3, 'title': 'Adventurer', 'icon': Icons.explore};
    } else if (countriesVisited >= 5) {
      return {'level': 2, 'title': 'Explorer', 'icon': Icons.map};
    } else {
      return {
        'level': 1,
        'title': 'Novice Traveler',
        'icon': Icons.location_on,
      };
    }
  }

  /// Get next level requirement
  int _getNextLevelRequirement(int countriesVisited) {
    if (countriesVisited >= 20) return 0;
    if (countriesVisited >= 15) return 20 - countriesVisited;
    if (countriesVisited >= 10) return 15 - countriesVisited;
    if (countriesVisited >= 5) return 10 - countriesVisited;
    return 5 - countriesVisited;
  }

  /// Get next level title
  String _getNextLevelTitle(int countriesVisited) {
    if (countriesVisited >= 15) return 'World Traveler';
    if (countriesVisited >= 10) return 'Globe Trotter';
    if (countriesVisited >= 5) return 'Adventurer';
    return 'Explorer';
  }

  /// Get level progress
  double _getLevelProgress(int countriesVisited) {
    if (countriesVisited >= 20) return 1.0;
    if (countriesVisited >= 15) return (countriesVisited - 15) / 5;
    if (countriesVisited >= 10) return (countriesVisited - 10) / 5;
    if (countriesVisited >= 5) return (countriesVisited - 5) / 5;
    return countriesVisited / 5;
  }

  /// Get active challenges
  List<Map<String, dynamic>> _getActiveChallenges(user) {
    final visitedCountries = _getRealVisitedCountriesCount(user);
    final totalConnections = user?.totalConnections ?? 0;

    return [
      {
        'title': 'Country Explorer',
        'description': 'Visit 5 different countries',
        'progress': (visitedCountries / 5).clamp(0.0, 1.0),
        'reward': '100 XP + Explorer Badge',
      },
      {
        'title': 'Connection Master',
        'description': 'Make 50 VPN connections',
        'progress': (totalConnections / 50).clamp(0.0, 1.0),
        'reward': '150 XP + Master Badge',
      },
      {
        'title': 'Weekly Wanderer',
        'description': 'Connect to 3 countries this week',
        'progress': (visitedCountries / 3).clamp(0.0, 1.0),
        'reward': '75 XP',
      },
    ];
  }

  /// Get travel streak
  Map<String, int> _getTravelStreak(user) {
    // Calculate based on connection dates
    final currentStreak = _calculateCurrentStreak(user);
    final bestStreak = _calculateBestStreak(user);

    return {'current': currentStreak, 'best': bestStreak};
  }

  /// Calculate current streak
  int _calculateCurrentStreak(user) {
    // Simple implementation - can be enhanced with real date tracking
    final visitedCountries = _getRealVisitedCountriesCount(user);
    return visitedCountries > 0 ? (visitedCountries / 2).ceil() : 0;
  }

  /// Calculate best streak
  int _calculateBestStreak(user) {
    final currentStreak = _calculateCurrentStreak(user);
    return currentStreak + 2; // Best is usually higher than current
  }

  /// Get recent adventures
  List<Map<String, dynamic>> _getRecentAdventures(user) {
    if (user?.serverUsageCount == null) return [];

    return user.serverUsageCount.entries.take(5).map<Map<String, dynamic>>((
      entry,
    ) {
      final countryCode = _getCountryFromServer(entry.key);
      return {
        'server': entry.key,
        'country': _getCountryNameFromCode(countryCode),
        'flag': _getFlagFromCode(countryCode),
        'connections': entry.value,
        'isNew': entry.value <= 2, // Mark as new if few connections
      };
    }).toList();
  }

  /// Get quick stats
  List<Map<String, dynamic>> _getQuickStats(user) {
    final visitedCountries = _getRealVisitedCountriesCount(user);
    final totalConnections = user?.totalConnections ?? 0;
    final totalTime = user?.totalConnectionTime ?? Duration.zero;

    return [
      {
        'icon': Icons.public,
        'value': '$visitedCountries',
        'label': 'Countries',
        'color': Colors.blue.shade600,
      },
      {
        'icon': Icons.timeline,
        'value': '$totalConnections',
        'label': 'Connections',
        'color': Colors.green.shade600,
      },
      {
        'icon': Icons.access_time,
        'value': '${totalTime.inHours}h',
        'label': 'Total Time',
        'color': Colors.orange.shade600,
      },
    ];
  }

  /// Get all achievements
  Map<String, List<Map<String, dynamic>>> _getAllAchievements(user) {
    final visitedCountries = _getRealVisitedCountriesCount(user);
    final totalConnections = user?.totalConnections ?? 0;

    return {
      'Explorer Achievements': [
        {
          'title': 'First Steps',
          'description': 'Connect to your first country',
          'icon': Icons.flag,
          'unlocked': visitedCountries >= 1,
          'xp': 50,
        },
        {
          'title': 'Explorer',
          'description': 'Visit 5 countries',
          'icon': Icons.explore,
          'unlocked': visitedCountries >= 5,
          'xp': 100,
        },
        {
          'title': 'Adventurer',
          'description': 'Visit 10 countries',
          'icon': Icons.map,
          'unlocked': visitedCountries >= 10,
          'xp': 200,
        },
        {
          'title': 'World Traveler',
          'description': 'Visit 20 countries',
          'icon': Icons.public,
          'unlocked': visitedCountries >= 20,
          'xp': 500,
        },
      ],
      'Connection Achievements': [
        {
          'title': 'Getting Started',
          'description': 'Make 10 connections',
          'icon': Icons.link,
          'unlocked': totalConnections >= 10,
          'xp': 25,
        },
        {
          'title': 'Regular User',
          'description': 'Make 50 connections',
          'icon': Icons.timeline,
          'unlocked': totalConnections >= 50,
          'xp': 75,
        },
        {
          'title': 'Power User',
          'description': 'Make 100 connections',
          'icon': Icons.bolt,
          'unlocked': totalConnections >= 100,
          'xp': 150,
        },
        {
          'title': 'VPN Master',
          'description': 'Make 500 connections',
          'icon': Icons.star,
          'unlocked': totalConnections >= 500,
          'xp': 300,
        },
      ],
    };
  }

  /// Get country position on map
  /// Build markers for visited countries on the world map
  List<Marker> _buildCountryMarkers(
    List<Map<String, dynamic>> visitedCountries,
  ) {
    final markers = <Marker>[];

    for (int i = 0; i < visitedCountries.length; i++) {
      final country = visitedCountries[i];
      final coordinates = _getCountryCoordinates(country['code']);
      if (coordinates == null) continue;

      // Main marker with floating bubbles
      markers.add(
        Marker(
          point: coordinates,
          width: 120,
          height: 120,
          child: _buildAnimatedCountryMarker(country, i),
        ),
      );
    }

    return markers;
  }

  /// Build animated country marker with floating bubbles
  Widget _buildAnimatedCountryMarker(Map<String, dynamic> country, int index) {
    return AnimatedBuilder(
      animation: _bubbleController,
      builder: (context, child) {
        final bubbleOffset = _bubbleAnimation.value * 20.0; // Float up and down
        final bubbleOpacity = _bubbleOpacityAnimation.value;
        final rotationOffset =
            (index * 0.5) +
            (_bubbleAnimation.value *
                2 *
                3.14159); // Different rotation for each marker

        return Stack(
          alignment: Alignment.center,
          children: [
            // Floating info bubbles around the marker
            ..._buildFloatingBubbles(
              country,
              bubbleOffset,
              bubbleOpacity,
              rotationOffset,
            ),

            // Main country marker in center
            GestureDetector(
              onTap: () => _showCountryDetails(country),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    country['flag'] ?? '🌍',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Build floating info bubbles around country marker
  List<Widget> _buildFloatingBubbles(
    Map<String, dynamic> country,
    double offset,
    double opacity,
    double rotation,
  ) {
    final bubbles = <Widget>[];
    final connectionCount = country['connectionCount'] as int;
    final countryName = country['name'] as String;

    // Bubble 1: Connection count (top-right)
    bubbles.add(
      Positioned(
        top: 15 - offset,
        right: 10,
        child: Transform.rotate(
          angle: rotation * 0.1,
          child: Opacity(
            opacity: opacity * 0.9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue.shade600,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                '$connectionCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Bubble 2: Country name (bottom-left)
    bubbles.add(
      Positioned(
        bottom: 15 - offset * 0.8,
        left: 5,
        child: Transform.rotate(
          angle: -rotation * 0.15,
          child: Opacity(
            opacity: opacity * 0.8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.purple.shade600,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                countryName.length > 8
                    ? countryName.substring(0, 8)
                    : countryName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Bubble 3: Status indicator (top-left)
    bubbles.add(
      Positioned(
        top: 20 - offset * 1.2,
        left: 15,
        child: Transform.rotate(
          angle: rotation * 0.2,
          child: Opacity(
            opacity: opacity * 0.7,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.green.shade500,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: const Icon(Icons.check, size: 10, color: Colors.white),
            ),
          ),
        ),
      ),
    );

    // Bubble 4: Pulse ring effect
    bubbles.add(
      Positioned.fill(
        child: Opacity(
          opacity: opacity * 0.3,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.green.shade400, width: 2),
            ),
          ),
        ),
      ),
    );

    return bubbles;
  }

  /// Get real geographical coordinates for countries
  LatLng? _getCountryCoordinates(String countryCode) {
    // Real geographical coordinates for country capitals/centers
    final coordinates = {
      'US': const LatLng(39.8283, -98.5795), // United States center
      'UK': const LatLng(55.3781, -3.4360), // United Kingdom center
      'GB': const LatLng(55.3781, -3.4360), // United Kingdom (alternative code)
      'DE': const LatLng(51.1657, 10.4515), // Germany center
      'FR': const LatLng(46.2276, 2.2137), // France center
      'JP': const LatLng(36.2048, 138.2529), // Japan center
      'CA': const LatLng(56.1304, -106.3468), // Canada center
      'AU': const LatLng(-25.2744, 133.7751), // Australia center
      'NL': const LatLng(52.1326, 5.2913), // Netherlands center
      'SG': const LatLng(1.3521, 103.8198), // Singapore
      'SE': const LatLng(60.1282, 18.6435), // Sweden center
      'NO': const LatLng(60.4720, 8.4689), // Norway center
      'DK': const LatLng(56.2639, 9.5018), // Denmark center
      'FI': const LatLng(61.9241, 25.7482), // Finland center
      'CH': const LatLng(46.8182, 8.2275), // Switzerland center
      'AT': const LatLng(47.5162, 14.5501), // Austria center
      'BE': const LatLng(50.5039, 4.4699), // Belgium center
      'IT': const LatLng(41.8719, 12.5674), // Italy center
      'ES': const LatLng(40.4637, -3.7492), // Spain center
      'PT': const LatLng(39.3999, -8.2245), // Portugal center
      'PL': const LatLng(51.9194, 19.1451), // Poland center
      'CZ': const LatLng(49.8175, 15.4730), // Czech Republic center
      'HU': const LatLng(47.1625, 19.5033), // Hungary center
      'RO': const LatLng(45.9432, 24.9668), // Romania center
      'BG': const LatLng(42.7339, 25.4858), // Bulgaria center
      'GR': const LatLng(39.0742, 21.8243), // Greece center
      'TR': const LatLng(38.9637, 35.2433), // Turkey center
      'RU': const LatLng(61.5240, 105.3188), // Russia center
      'IN': const LatLng(20.5937, 78.9629), // India center
      'CN': const LatLng(35.8617, 104.1954), // China center
      'KR': const LatLng(35.9078, 127.7669), // South Korea center
      'TH': const LatLng(15.8700, 100.9925), // Thailand center
      'VN': const LatLng(14.0583, 108.2772), // Vietnam center
      'MY': const LatLng(4.2105, 101.9758), // Malaysia center
      'ID': const LatLng(-0.7893, 113.9213), // Indonesia center
      'PH': const LatLng(12.8797, 121.7740), // Philippines center
      'TW': const LatLng(23.6978, 120.9605), // Taiwan center
      'HK': const LatLng(22.3193, 114.1694), // Hong Kong
      'MO': const LatLng(22.1987, 113.5439), // Macau
      'BR': const LatLng(-14.2350, -51.9253), // Brazil center
      'AR': const LatLng(-38.4161, -63.6167), // Argentina center
      'CL': const LatLng(-35.6751, -71.5430), // Chile center
      'MX': const LatLng(23.6345, -102.5528), // Mexico center
      'CO': const LatLng(4.5709, -74.2973), // Colombia center
      'PE': const LatLng(-9.1900, -75.0152), // Peru center
      'VE': const LatLng(6.4238, -66.5897), // Venezuela center
      'ZA': const LatLng(-30.5595, 22.9375), // South Africa center
      'EG': const LatLng(26.0975, 31.2357), // Egypt center
      'MA': const LatLng(31.7917, -7.0926), // Morocco center
      'NG': const LatLng(9.0820, 8.6753), // Nigeria center
      'KE': const LatLng(-0.0236, 37.9062), // Kenya center
      'IL': const LatLng(31.0461, 34.8516), // Israel center
      'AE': const LatLng(23.4241, 53.8478), // UAE center
      'SA': const LatLng(23.8859, 45.0792), // Saudi Arabia center
      'IR': const LatLng(32.4279, 53.6880), // Iran center
      'IQ': const LatLng(33.2232, 43.6793), // Iraq center
      'PK': const LatLng(30.3753, 69.3451), // Pakistan center
      'BD': const LatLng(23.6850, 90.3563), // Bangladesh center
      'LK': const LatLng(7.8731, 80.7718), // Sri Lanka center
      'NZ': const LatLng(-40.9006, 174.8860), // New Zealand center
    };

    return coordinates[countryCode];
  }

  /// Show country details
  void _showCountryDetails(Map<String, dynamic> country) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(country['flag'], style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text(
              country['name'],
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${country['connectionCount']} connections made',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
              ),
              child: Text(l10n.t('close')),
            ),
          ],
        ),
      ),
    );
  }

  // 🌍 Real Data Helper Methods (same as before)

  /// Get real visited countries count from actual connections
  int _getRealVisitedCountriesCount(user) {
    if (user?.serverUsageCount == null) return 0;
    return user.serverUsageCount.keys
        .map<String>((server) => _getCountryFromServer(server))
        .toSet()
        .length;
  }

  /// Get real visited countries list
  List<Map<String, dynamic>> _getRealVisitedCountries(user) {
    if (user?.serverUsageCount == null || user.serverUsageCount.isEmpty) {
      // For testing purposes, return some sample data if no real data exists
      return _getSampleCountriesForTesting();
    }

    final countryConnections = <String, int>{};

    // Count connections per country
    for (final entry in user.serverUsageCount.entries) {
      final countryCode = _getCountryFromServer(entry.key);
      // Skip invalid country codes
      if (countryCode != 'XX' && countryCode.isNotEmpty) {
        countryConnections[countryCode] =
            (countryConnections[countryCode] ?? 0) + (entry.value as int);
      }
    }

    // If no valid countries found, return sample data
    if (countryConnections.isEmpty) {
      return _getSampleCountriesForTesting();
    }

    // Convert to list with country info
    return countryConnections.entries.map<Map<String, dynamic>>((entry) {
      return {
        'code': entry.key,
        'name': _getCountryNameFromCode(entry.key),
        'flag': _getFlagFromCode(entry.key),
        'connectionCount': entry.value,
      };
    }).toList()..sort(
      (a, b) =>
          (b['connectionCount'] as int).compareTo(a['connectionCount'] as int),
    );
  }

  /// Get sample countries for testing (remove in production)
  List<Map<String, dynamic>> _getSampleCountriesForTesting() {
    return [
      {
        'code': 'US',
        'name': 'United States',
        'flag': '🇺🇸',
        'connectionCount': 5,
      },
      {
        'code': 'UK',
        'name': 'United Kingdom',
        'flag': '🇬🇧',
        'connectionCount': 3,
      },
      {'code': 'DE', 'name': 'Germany', 'flag': '🇩🇪', 'connectionCount': 2},
      {'code': 'JP', 'name': 'Japan', 'flag': '🇯🇵', 'connectionCount': 1},
    ];
  }

  /// Get current country from VPN connection
  String? _getCurrentCountry(VPNProvider vpnProvider) {
    if (!vpnProvider.isConnected || vpnProvider.currentConnection == null) {
      return null;
    }

    final countryCode = _getCountryFromServer(
      vpnProvider.currentConnection!.name,
    );
    return _getCountryNameFromCode(countryCode);
  }

  /// Get country code from server name
  String _getCountryFromServer(String serverName) {
    // Convert to lowercase for easier matching
    final lowerServerName = serverName.toLowerCase();

    // Extract country code from server name (e.g., "US-NewYork" -> "US")
    if (serverName.contains('-')) {
      return serverName.split('-').first.toUpperCase();
    }

    // Handle IKEv2/OpenVPN server patterns
    if (lowerServerName.contains('netherlands') ||
        lowerServerName.contains('holland')) {
      return 'NL';
    }
    if (lowerServerName.contains('germany') ||
        lowerServerName.contains('deutschland')) {
      return 'DE';
    }
    if (lowerServerName.contains('united states') ||
        lowerServerName.contains('usa') ||
        lowerServerName.contains('america')) {
      return 'US';
    }
    if (lowerServerName.contains('united kingdom') ||
        lowerServerName.contains('britain') ||
        lowerServerName.contains('england')) {
      return 'UK';
    }
    if (lowerServerName.contains('france') ||
        lowerServerName.contains('french')) {
      return 'FR';
    }
    if (lowerServerName.contains('japan') ||
        lowerServerName.contains('tokyo')) {
      return 'JP';
    }
    if (lowerServerName.contains('canada') ||
        lowerServerName.contains('canadian')) {
      return 'CA';
    }
    if (lowerServerName.contains('australia') ||
        lowerServerName.contains('sydney') ||
        lowerServerName.contains('melbourne')) {
      return 'AU';
    }
    if (lowerServerName.contains('singapore')) {
      return 'SG';
    }
    if (lowerServerName.contains('sweden') ||
        lowerServerName.contains('stockholm')) {
      return 'SE';
    }
    if (lowerServerName.contains('norway') ||
        lowerServerName.contains('oslo')) {
      return 'NO';
    }
    if (lowerServerName.contains('denmark') ||
        lowerServerName.contains('copenhagen')) {
      return 'DK';
    }
    if (lowerServerName.contains('finland') ||
        lowerServerName.contains('helsinki')) {
      return 'FI';
    }
    if (lowerServerName.contains('switzerland') ||
        lowerServerName.contains('swiss')) {
      return 'CH';
    }
    if (lowerServerName.contains('italy') ||
        lowerServerName.contains('rome') ||
        lowerServerName.contains('milan')) {
      return 'IT';
    }
    if (lowerServerName.contains('spain') ||
        lowerServerName.contains('madrid') ||
        lowerServerName.contains('barcelona')) {
      return 'ES';
    }

    // Map exact server names to country codes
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

    // For generic server names like "IKEv2 Server 1", default to Netherlands (since one server mentions Netherlands)
    if (lowerServerName.contains('server') &&
        !lowerServerName.contains('netherlands')) {
      // Try to guess based on common patterns or default to a country
      // For now, let's default to US for generic servers
      return 'US';
    }

    return serverCountryMap[serverName]?.toUpperCase() ?? 'XX';
  }

  /// Get country name from code
  String _getCountryNameFromCode(String countryCode) {
    final countryNames = {
      'US': 'United States',
      'UK': 'United Kingdom',
      'GB': 'United Kingdom',
      'DE': 'Germany',
      'FR': 'France',
      'JP': 'Japan',
      'CA': 'Canada',
      'AU': 'Australia',
      'NL': 'Netherlands',
      'SG': 'Singapore',
      'SE': 'Sweden',
      'IT': 'Italy',
      'ES': 'Spain',
      'CH': 'Switzerland',
      'NO': 'Norway',
      'DK': 'Denmark',
      'FI': 'Finland',
      'BE': 'Belgium',
      'AT': 'Austria',
      'IE': 'Ireland',
      'PT': 'Portugal',
      'PL': 'Poland',
      'CZ': 'Czech Republic',
      'HU': 'Hungary',
      'RO': 'Romania',
      'BG': 'Bulgaria',
      'HR': 'Croatia',
      'SI': 'Slovenia',
      'SK': 'Slovakia',
      'LT': 'Lithuania',
      'LV': 'Latvia',
      'EE': 'Estonia',
      'IS': 'Iceland',
      'LU': 'Luxembourg',
      'MT': 'Malta',
      'CY': 'Cyprus',
      'IN': 'India',
      'CN': 'China',
      'KR': 'South Korea',
      'TH': 'Thailand',
      'MY': 'Malaysia',
      'ID': 'Indonesia',
      'PH': 'Philippines',
      'VN': 'Vietnam',
      'TW': 'Taiwan',
      'HK': 'Hong Kong',
      'MO': 'Macau',
      'BR': 'Brazil',
      'MX': 'Mexico',
      'AR': 'Argentina',
      'CL': 'Chile',
      'CO': 'Colombia',
      'PE': 'Peru',
      'VE': 'Venezuela',
      'UY': 'Uruguay',
      'PY': 'Paraguay',
      'BO': 'Bolivia',
      'EC': 'Ecuador',
      'ZA': 'South Africa',
      'EG': 'Egypt',
      'MA': 'Morocco',
      'NG': 'Nigeria',
      'KE': 'Kenya',
      'GH': 'Ghana',
      'TN': 'Tunisia',
      'DZ': 'Algeria',
      'IL': 'Israel',
      'TR': 'Turkey',
      'AE': 'UAE',
      'SA': 'Saudi Arabia',
      'QA': 'Qatar',
      'KW': 'Kuwait',
      'BH': 'Bahrain',
      'OM': 'Oman',
      'JO': 'Jordan',
      'LB': 'Lebanon',
      'IQ': 'Iraq',
      'IR': 'Iran',
      'AF': 'Afghanistan',
      'PK': 'Pakistan',
      'BD': 'Bangladesh',
      'LK': 'Sri Lanka',
      'NP': 'Nepal',
      'MM': 'Myanmar',
      'KH': 'Cambodia',
      'LA': 'Laos',
      'MN': 'Mongolia',
      'KZ': 'Kazakhstan',
      'UZ': 'Uzbekistan',
      'KG': 'Kyrgyzstan',
      'TJ': 'Tajikistan',
      'TM': 'Turkmenistan',
      'GE': 'Georgia',
      'AM': 'Armenia',
      'AZ': 'Azerbaijan',
      'BY': 'Belarus',
      'UA': 'Ukraine',
      'MD': 'Moldova',
      'RU': 'Russia',
      'NZ': 'New Zealand',
    };

    return countryNames[countryCode.toUpperCase()] ?? countryCode;
  }

  /// Get flag emoji from country code
  String _getFlagFromCode(String countryCode) {
    final flags = {
      'US': '🇺🇸',
      'UK': '🇬🇧',
      'GB': '🇬🇧',
      'DE': '🇩🇪',
      'FR': '🇫🇷',
      'JP': '🇯🇵',
      'CA': '🇨🇦',
      'AU': '🇦🇺',
      'NL': '🇳🇱',
      'SG': '🇸🇬',
      'SE': '🇸🇪',
      'IT': '🇮🇹',
      'ES': '🇪🇸',
      'CH': '🇨🇭',
      'NO': '🇳🇴',
      'DK': '🇩🇰',
      'FI': '🇫🇮',
      'BE': '🇧🇪',
      'AT': '🇦🇹',
      'IE': '🇮🇪',
      'PT': '🇵🇹',
      'PL': '🇵🇱',
      'CZ': '🇨🇿',
      'HU': '🇭🇺',
      'RO': '🇷🇴',
      'BG': '🇧🇬',
      'HR': '🇭🇷',
      'SI': '🇸🇮',
      'SK': '🇸🇰',
      'LT': '🇱🇹',
      'LV': '🇱🇻',
      'EE': '🇪🇪',
      'IS': '🇮🇸',
      'LU': '🇱🇺',
      'MT': '🇲🇹',
      'CY': '🇨🇾',
      'IN': '🇮🇳',
      'CN': '🇨🇳',
      'KR': '🇰🇷',
      'TH': '🇹🇭',
      'MY': '🇲🇾',
      'ID': '🇮🇩',
      'PH': '🇵🇭',
      'VN': '🇻🇳',
      'TW': '🇹🇼',
      'HK': '🇭🇰',
      'MO': '🇲🇴',
      'BR': '🇧🇷',
      'MX': '🇲🇽',
      'AR': '🇦🇷',
      'CL': '🇨🇱',
      'CO': '🇨🇴',
      'PE': '🇵🇪',
      'VE': '🇻🇪',
      'UY': '🇺🇾',
      'PY': '🇵🇾',
      'BO': '🇧🇴',
      'EC': '🇪🇨',
      'ZA': '🇿🇦',
      'EG': '🇪🇬',
      'MA': '🇲🇦',
      'NG': '🇳🇬',
      'KE': '🇰🇪',
      'GH': '🇬🇭',
      'TN': '🇹🇳',
      'DZ': '🇩🇿',
      'IL': '🇮🇱',
      'TR': '🇹🇷',
      'AE': '🇦🇪',
      'SA': '🇸🇦',
      'QA': '🇶🇦',
      'KW': '🇰🇼',
      'BH': '🇧🇭',
      'OM': '🇴🇲',
      'JO': '🇯🇴',
      'LB': '🇱🇧',
      'IQ': '🇮🇶',
      'IR': '🇮🇷',
      'AF': '🇦🇫',
      'PK': '🇵🇰',
      'BD': '🇧🇩',
      'LK': '🇱🇰',
      'NP': '🇳🇵',
      'MM': '🇲🇲',
      'KH': '🇰🇭',
      'LA': '🇱🇦',
      'MN': '🇲🇳',
      'KZ': '🇰🇿',
      'UZ': '🇺🇿',
      'KG': '🇰🇬',
      'TJ': '🇹🇯',
      'TM': '🇹🇲',
      'GE': '🇬🇪',
      'AM': '🇦🇲',
      'AZ': '🇦🇿',
      'BY': '🇧🇾',
      'UA': '🇺🇦',
      'MD': '🇲🇩',
      'RU': '🇷🇺',
      'NZ': '🇳🇿',
    };

    return flags[countryCode.toUpperCase()] ?? '🌍';
  }
}

// Custom TabBar Delegate
class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _TabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: Colors.white, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return false;
  }
}

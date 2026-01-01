import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class BottomNavigationWidget extends StatefulWidget {
  final int currentScreenIndex;
  final bool isConnected;
  final bool isLoading;
  final String selectedServer;
  final String selectedProtocol;
  final bool killSwitchEnabled;
  final VoidCallback onServerSelection;
  final VoidCallback onToggleConnection;
  final Function(int) onNavigateToScreen;

  const BottomNavigationWidget({
    super.key,
    required this.currentScreenIndex,
    required this.isConnected,
    required this.isLoading,
    required this.selectedServer,
    required this.selectedProtocol,
    required this.killSwitchEnabled,
    required this.onServerSelection,
    required this.onToggleConnection,
    required this.onNavigateToScreen,
  });

  @override
  State<BottomNavigationWidget> createState() => _BottomNavigationWidgetState();
}

class _BottomNavigationWidgetState extends State<BottomNavigationWidget>
    with TickerProviderStateMixin {
  // Localization getter
  AppLocalizations get l10n => AppLocalizations.of(context);
  late AnimationController _serverIconController;
  late AnimationController _centerButtonController;
  late AnimationController _centerIconController;
  late AnimationController _navItemController;

  @override
  void initState() {
    super.initState();
    _serverIconController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    )..repeat();

    _centerButtonController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _centerIconController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _navItemController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _serverIconController.dispose();
    _centerButtonController.dispose();
    _centerIconController.dispose();
    _navItemController.dispose();
    super.dispose();
  }

  double _getDynamicHeight() {
    switch (widget.currentScreenIndex) {
      case 0: // Home/Explore screen
        // Home screen has server info card + navigation bar
        return 165; // Server card (~80) + navigation bar (~85)
      case 1: // Settings screen
        // Settings screen only needs navigation bar
        return 80;
      case 2: // Profile screen
        // Profile screen only needs navigation bar
        return 80;
      case 3: // Notifications/Alerts screen
        // Notifications screen only needs navigation bar
        return 80;
      default:
        return 80; // Default height
    }
  }

  @override
  Widget build(BuildContext context) {
    // Calculate dynamic height based on current screen
    double dynamicHeight = _getDynamicHeight();

    // Trigger animations when connection status changes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (widget.isConnected) {
          _centerButtonController.forward();
          _centerIconController.forward();
        } else {
          _centerButtonController.reverse();
          _centerIconController.reverse();
        }
      }
    });

    return SafeArea(
      child: Container(
        height: dynamicHeight,
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 23),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Enhanced Server info card (only show on home screen)
            if (widget.currentScreenIndex == 0)
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeInOut,
                margin: const EdgeInsets.only(bottom: 10, top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.purple.shade50, Colors.blue.shade50],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.purple.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.purple.withOpacity(0.15),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.1),
                      blurRadius: 25,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Enhanced server icon
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.purple.shade400,
                            Colors.blue.shade500,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.purple.withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: RotationTransition(
                        turns: _serverIconController,
                        child: Icon(
                          Icons.public,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.selectedServer,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.purple.shade800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.green.shade400,
                                      Colors.green.shade600,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.green.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.security,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      widget.selectedProtocol,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Kill Switch Indicator
                              if (widget.killSwitchEnabled) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade600,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.red.withOpacity(0.3),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.block,
                                        color: Colors.white,
                                        size: 10,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        l10n.t('kill'),
                                        style: const TextStyle(
                                          fontSize: 9,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Enhanced switch button
                    GestureDetector(
                      onTap: () {
                        widget.onServerSelection();
                        // Trigger bounce animation
                        _navItemController.forward().then(
                          (_) => _navItemController.reverse(),
                        );
                      },
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 1.0, end: 0.95).animate(
                          CurvedAnimation(
                            parent: _navItemController,
                            curve: Curves.easeInOut,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.purple.shade400,
                                Colors.blue.shade500,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white, width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.purple.withOpacity(0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.swap_horiz,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.t('switch'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Enhanced Main navigation container
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Colors.grey.shade50],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.white.withOpacity(0.8),
                      blurRadius: 1,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Left navigation items
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildNavItem(
                            Icons.public,
                            l10n.t('explore'),
                            widget.currentScreenIndex == 0,
                            widget.onServerSelection,
                          ),
                          _buildNavItem(
                            Icons.notifications_active,
                            l10n.t('alerts'),
                            widget.currentScreenIndex == 3,
                            () => widget.onNavigateToScreen(3),
                          ),
                        ],
                      ),
                    ),

                    // Enhanced Center button
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                      width: 70,
                      height: 70,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: widget.currentScreenIndex == 0
                              ? (widget.isConnected
                                    ? [
                                        Colors.green.shade400,
                                        Colors.green.shade600,
                                      ]
                                    : [
                                        Colors.purple.shade400,
                                        Colors.blue.shade500,
                                      ])
                              : [Colors.purple.shade400, Colors.blue.shade500],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color:
                                (widget.currentScreenIndex == 0
                                        ? (widget.isConnected
                                              ? Colors.green
                                              : Colors.purple)
                                        : Colors.purple)
                                    .withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: Colors.white.withOpacity(0.8),
                            blurRadius: 1,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: widget.currentScreenIndex == 0
                              ? (widget.isLoading
                                    ? null
                                    : widget.onToggleConnection)
                              : () => widget.onNavigateToScreen(0),
                          customBorder: const CircleBorder(),
                          child: Center(
                            child: widget.currentScreenIndex == 0
                                ? (widget.isLoading
                                      ? const SizedBox(
                                          width: 28,
                                          height: 28,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 3,
                                          ),
                                        )
                                      : AnimatedBuilder(
                                          animation: _centerIconController,
                                          builder: (context, child) {
                                            return Transform.scale(
                                              scale:
                                                  1.0 +
                                                  (_centerIconController.value *
                                                      0.1),
                                              child: Icon(
                                                widget.isConnected
                                                    ? Icons.rocket_launch
                                                    : Icons.rocket_launch,
                                                color: Colors.white,
                                                size: 28,
                                              ),
                                            );
                                          },
                                        ))
                                : AnimatedScale(
                                    duration: const Duration(milliseconds: 200),
                                    scale: 1.0,
                                    child: Icon(
                                      Icons.home,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),

                    // Right navigation items
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildNavItem(
                            Icons.person,
                            l10n.t('profile'),
                            widget.currentScreenIndex == 2,
                            () => widget.onNavigateToScreen(2),
                          ),
                          _buildNavItem(
                            Icons.settings,
                            l10n.t('settings'),
                            widget.currentScreenIndex == 1,
                            () => widget.onNavigateToScreen(1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
    IconData icon,
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: () {
        onTap();
        // Trigger animation when tapped
        _navItemController.forward().then((_) => _navItemController.reverse());
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.elasticOut,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.purple.shade100, Colors.blue.shade100],
                      )
                    : null,
                borderRadius: BorderRadius.circular(12),
                border: isSelected
                    ? Border.all(color: Colors.purple.shade300, width: 1.5)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? Colors.purple.withOpacity(0.2)
                        : Colors.transparent,
                    blurRadius: isSelected ? 8 : 0,
                    offset: isSelected ? const Offset(0, 3) : Offset.zero,
                  ),
                ],
              ),
              child: ScaleTransition(
                scale: Tween<double>(begin: 1.0, end: 1.2).animate(
                  CurvedAnimation(
                    parent: _navItemController,
                    curve: Curves.elasticOut,
                  ),
                ),
                child: RotationTransition(
                  turns: Tween<double>(begin: 0.0, end: 0.1).animate(
                    CurvedAnimation(
                      parent: _navItemController,
                      curve: Curves.easeInOut,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: isSelected
                        ? Colors.purple.shade600
                        : Colors.grey.shade600,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: isSelected ? 10 : 9,
                color: isSelected
                    ? Colors.purple.shade600
                    : Colors.grey.shade600,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.2,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/session_provider.dart';
import '../providers/auth_provider.dart';
import '../services/notification_permission_service.dart';
import '../l10n/app_localizations.dart';
import 'login_screen.dart';
import 'intro_screen.dart';
import 'home_screen.dart';
import 'home_screen_simple.dart';
import 'home_screen_minimal.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _introCompleted = false;
  String _selectedTheme = 'current';

  // Splash animation controllers
  AnimationController? _controller;
  Animation<double>? _scaleAnimation;
  Animation<double>? _opacityAnimation;
  Animation<double>? _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh intro status when dependencies change
    _checkIntroCompleted();
  }

  Future<void> _initialize() async {
    // Setup splash animations
    _controller = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller!,
        curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
      ),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller!,
        curve: const Interval(0.0, 0.8, curve: Curves.easeIn),
      ),
    );

    _slideAnimation = Tween<double>(begin: 50.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller!,
        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
      ),
    );

    // Start animation
    _controller!.forward();

    // Check if intro is completed
    await _checkIntroCompleted();

    // Load theme
    await _loadTheme();

    // Then check auth
    final sessionProvider = Provider.of<SessionProvider>(context, listen: false);
    await sessionProvider.checkSession();
 
    // Sync with AuthProvider
    if (sessionProvider.isAuthenticated && mounted) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = sessionProvider.sessionToken;
      final account = sessionProvider.account;
      final username = account?.username;
      final password = account?.password;
      if (token != null && username != null) {
        // Run in background to not block splash too long, or await if critical
        authProvider.restoreSession(token, username, password: password); 
      }
    }  

    // Check notification permission after auth check
    await _checkNotificationPermission();

    // Wait for animation to complete
    await Future.delayed(const Duration(seconds: 3));

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _checkIntroCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final introCompleted = prefs.getBool('introCompleted') ?? false;
      if (mounted && _introCompleted != introCompleted) {
        setState(() {
          _introCompleted = introCompleted;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _introCompleted = false;
        });
      }
    }
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final theme = prefs.getString('appTheme') ?? 'current';
      if (mounted) {
        setState(() {
          _selectedTheme = theme;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _selectedTheme = 'current';
        });
      }
    }
  }

  Future<void> _checkNotificationPermission() async {
    try {
      // Only check notification permission if user is logged in
      final sessionProvider = Provider.of<SessionProvider>(context, listen: false);
      if (sessionProvider.isAuthenticated) {
        final notificationService = NotificationPermissionService();
        final isGranted = await notificationService
            .isNotificationPermissionGranted();

        if (!isGranted && mounted) {
          // Request permission with a small delay to avoid interrupting the splash screen
          await Future.delayed(const Duration(milliseconds: 500));
          if (mounted) {
            await notificationService.ensureNotificationPermission(context);
          }
        }
      }
    } catch (e) {
      // Silently handle notification permission errors
      print('⚠️ Notification permission check failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _controller == null) {
      // Show theme-specific splash screen
      switch (_selectedTheme) {
        case 'simple':
          return _buildSimpleThemeSplash();
        case 'minimal':
          return _buildMinimalThemeSplash();
        default:
          return _buildCurrentThemeSplash();
      }
    }

    return Consumer<SessionProvider>(
      builder: (context, sessionProvider, child) {
        // If not logged in, show login
        if (!sessionProvider.isAuthenticated) {
          return const LoginScreen();
        }

        // User is logged in
        // Check if intro is completed
        if (!_introCompleted) {
          return const IntroScreen();
        }

        // Intro completed, navigate to home with correct theme
        Widget homeScreen;
        switch (_selectedTheme) {
          case 'simple':
            homeScreen = const HomeScreenSimple();
            break;
          case 'minimal':
            homeScreen = const HomeScreenMinimal();
            break;
          default:
            homeScreen = const HomeScreen();
        }

        return homeScreen;
      },
    );
  }

  // Current Theme Splash - Modern & Colorful
  Widget _buildCurrentThemeSplash() {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: AnimatedBuilder(
        animation:
            _controller ??
            AnimationController(duration: Duration.zero, vsync: this),
        builder: (context, child) {
          return Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF5F7FA),
                  Color(0xFFE8EEF7),
                  Color(0xFFDCE6F5),
                ],
              ),
            ),
            child: Stack(
              children: [
                // Animated decorative circles
                Positioned(
                  top: -80,
                  right: -80,
                  child: Opacity(
                    opacity: (_opacityAnimation?.value ?? 0) * 0.15,
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF667EEA).withOpacity(0.4),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -100,
                  left: -100,
                  child: Opacity(
                    opacity: (_opacityAnimation?.value ?? 0) * 0.15,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFF764BA2).withOpacity(0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Floating geometric shapes
                Positioned(
                  top: 120,
                  left: 40,
                  child: Opacity(
                    opacity: (_opacityAnimation?.value ?? 0) * 0.3,
                    child: Transform.rotate(
                      angle: (_controller?.value ?? 0) * 0.5,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 180,
                  right: 50,
                  child: Opacity(
                    opacity: (_opacityAnimation?.value ?? 0) * 0.25,
                    child: Transform.rotate(
                      angle: -(_controller?.value ?? 0) * 0.3,
                      child: Container(
                        width: 45,
                        height: 45,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF667EEA),
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Main content
                SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Modern logo design with layered circles
                        Transform.scale(
                          scale: _scaleAnimation?.value ?? 0,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer pulse ring
                              Container(
                                width: 160,
                                height: 160,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      const Color(0xFF667EEA).withOpacity(0.1),
                                      const Color(0xFF764BA2).withOpacity(0.1),
                                    ],
                                  ),
                                ),
                              ),
                              // Middle ring
                              Container(
                                width: 130,
                                height: 130,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      const Color(0xFF667EEA).withOpacity(0.2),
                                      const Color(0xFF764BA2).withOpacity(0.2),
                                    ],
                                  ),
                                ),
                              ),
                              // Main icon container
                              Container(
                                width: 100,
                                height: 100,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF667EEA),
                                      Color(0xFF764BA2),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF667EEA,
                                      ).withOpacity(0.4),
                                      blurRadius: 25,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.security_rounded,
                                  size: 55,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 60),

                        // App name with gradient
                        Transform.translate(
                          offset: Offset(0, _slideAnimation?.value ?? 50),
                          child: Opacity(
                            opacity: _opacityAnimation?.value ?? 0,
                            child: ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                              ).createShader(bounds),
                              child: const Text(
                                'My VPN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 52,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Tagline
                        Transform.translate(
                          offset: Offset(0, _slideAnimation?.value ?? 50),
                          child: Opacity(
                            opacity: (_opacityAnimation?.value ?? 0) * 0.85,
                            child: Text(
                              l10n.t('app_tagline'),
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 100),

                        // Modern loading indicator with dots
                        Opacity(
                          opacity: _opacityAnimation?.value ?? 0,
                          child: Column(
                            children: [
                              SizedBox(
                                width: 40,
                                height: 40,
                                child: CircularProgressIndicator(
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF667EEA),
                                      ),
                                  strokeWidth: 3,
                                  backgroundColor: const Color(
                                    0xFF667EEA,
                                  ).withOpacity(0.1),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                l10n.t('loading'),
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 1.5,
                                ),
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
          );
        },
      ),
    );
  }

  // Simple Theme Splash - Clean & Blue
  Widget _buildSimpleThemeSplash() {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: AnimatedBuilder(
        animation:
            _controller ??
            AnimationController(duration: Duration.zero, vsync: this),
        builder: (context, child) {
          return Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1E3A8A),
                  Color(0xFF3B82F6),
                  Color(0xFF60A5FA),
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Simple animated shield icon
                    Transform.scale(
                      scale: _scaleAnimation?.value ?? 0,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.vpn_lock_rounded,
                          size: 60,
                          color: Color(0xFF3B82F6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 50),

                    // App name
                    Transform.translate(
                      offset: Offset(0, _slideAnimation?.value ?? 50),
                      child: Opacity(
                        opacity: _opacityAnimation?.value ?? 0,
                        child: const Text(
                          'My VPN',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 46,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Simple tagline
                    Transform.translate(
                      offset: Offset(0, _slideAnimation?.value ?? 50),
                      child: Opacity(
                        opacity: (_opacityAnimation?.value ?? 0) * 0.9,
                        child: Text(
                          l10n.t('app_tagline'),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 90),

                    // Loading indicator
                    Opacity(
                      opacity: _opacityAnimation?.value ?? 0,
                      child: Column(
                        children: [
                          SizedBox(
                            width: 38,
                            height: 38,
                            child: CircularProgressIndicator(
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                              strokeWidth: 3,
                              backgroundColor: Colors.white.withOpacity(0.2),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            l10n.t('loading'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Minimal Theme Splash - Ultra Minimal
  Widget _buildMinimalThemeSplash() {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedBuilder(
        animation:
            _controller ??
            AnimationController(duration: Duration.zero, vsync: this),
        builder: (context, child) {
          return SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Minimal logo - just a simple icon
                  Transform.scale(
                    scale: _scaleAnimation?.value ?? 0,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9333EA),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9333EA).withOpacity(0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.shield_outlined,
                        size: 48,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 45),

                  // Minimal text
                  Transform.translate(
                    offset: Offset(0, _slideAnimation?.value ?? 50),
                    child: Opacity(
                      opacity: _opacityAnimation?.value ?? 0,
                      child: const Text(
                        'My VPN',
                        style: TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Minimal subtitle
                  Transform.translate(
                    offset: Offset(0, _slideAnimation?.value ?? 50),
                    child: Opacity(
                      opacity: (_opacityAnimation?.value ?? 0) * 0.7,
                      child: Text(
                        l10n.t('app_tagline'),
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 80),

                  // Minimal loading
                  Opacity(
                    opacity: _opacityAnimation?.value ?? 0,
                    child: Column(
                      children: [
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF9333EA),
                            ),
                            strokeWidth: 2.5,
                            backgroundColor: const Color(
                              0xFF9333EA,
                            ).withOpacity(0.15),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n.t('loading'),
                          style: const TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

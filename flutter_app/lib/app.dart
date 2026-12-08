import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'firebase_service.dart';
import 'models/app_types.dart';
import 'services/backend_service.dart';
import 'theme/app_theme.dart';
import 'widgets/admin_app_shell.dart';
import 'widgets/standard_user_shell.dart';
import 'widgets/welcome_login_screen.dart';

const Duration _kSessionIdleTimeout = Duration(minutes: 30);

/// Root application widget matching src/App.tsx:
/// - Listens to Firebase Auth `idTokenChanges`
/// - Enforces verified email, session idle timeout, and mobile lifecycle presence
/// - Isolates AdminAppShell vs StandardUserShell by verified role
class SmartFitApp extends StatefulWidget {
  const SmartFitApp({super.key});

  @override
  State<SmartFitApp> createState() => _SmartFitAppState();
}

class _SmartFitAppState extends State<SmartFitApp> with WidgetsBindingObserver {
  bool _authLoading = true;
  bool _isAuthenticated = false;
  AppUserRole _currentUserRole = AppUserRole.standard;
  String? _activeSessionUid;

  // Device frame toggle for tablet/desktop preview vs full-bleed mobile canvas
  bool _isPhoneFrame = true;
  String _currentTime = '9:41';

  StreamSubscription<User?>? _authSub;
  Timer? _clockTimer;
  Timer? _idleTimer;
  DateTime _lastInteraction = DateTime.now();
  DateTime _lastPresenceTouch = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateClock();
    _clockTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _updateClock(),
    );
    _idleTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkIdleTimeout(),
    );

    _authSub = firebaseService.auth.idTokenChanges().listen(_onAuthChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _clockTimer?.cancel();
    _idleTimer?.cancel();
    super.dispose();
  }

  void _updateClock() {
    final now = DateTime.now();
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final mins = now.minute.toString().padLeft(2, '0');
    final next = '$hour12:$mins';
    if (next != _currentTime && mounted) {
      setState(() => _currentTime = next);
    }
  }

  void _bumpInteraction() {
    _lastInteraction = DateTime.now();
    if (_isAuthenticated) {
      final now = DateTime.now();
      if (now.difference(_lastPresenceTouch).inSeconds >= 15) {
        _lastPresenceTouch = now;
        if (_currentUserRole == AppUserRole.admin) {
          backendService.setAdminOnline();
        } else {
          backendService.setCustomerOnline();
        }
      }
    }
  }

  void _checkIdleTimeout() {
    if (!_isAuthenticated) return;
    if (DateTime.now().difference(_lastInteraction) >= _kSessionIdleTimeout) {
      unawaited(_handleLogout());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isAuthenticated) return;
    if (state == AppLifecycleState.resumed) {
      final user = firebaseService.auth.currentUser;
      if (user != null) {
        unawaited(user.getIdToken(false).catchError((_) => ''));
      }
      if (_currentUserRole == AppUserRole.admin) {
        backendService.setAdminOnline();
      } else {
        backendService.setCustomerOnline();
      }
    } else if (state == AppLifecycleState.inactive) {
      backendService.clearAllTypingStates();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      backendService.clearAllTypingStates();
      if (_currentUserRole == AppUserRole.admin) {
        unawaited(backendService.setAdminOffline());
      } else {
        unawaited(backendService.setCustomerOffline());
      }
    }
  }

  Future<void> _onAuthChanged(User? firebaseUser) async {
    if (!mounted) return;

    if (firebaseUser == null) {
      _activeSessionUid = null;
      await backendService.stopSession();
      if (!mounted) return;
      setState(() {
        _isAuthenticated = false;
        _currentUserRole = AppUserRole.standard;
        _authLoading = false;
      });
      return;
    }

    // Enforce verified email before allowing authenticated session access
    if (!firebaseUser.emailVerified) {
      _activeSessionUid = null;
      await backendService.stopSession();
      try {
        await firebaseService.auth.signOut();
      } catch (_) {}
      try {
        await firebaseService.googleSignIn.signOut();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isAuthenticated = false;
        _authLoading = false;
      });
      return;
    }

    // Token refresh notifications for the already-active UID skip full listener teardown
    if (_activeSessionUid == firebaseUser.uid) {
      return;
    }

    setState(() => _authLoading = true);
    try {
      final resolvedRole = await backendService.startSession(firebaseUser);
      if (!mounted) return;
      _activeSessionUid = firebaseUser.uid;
      _lastInteraction = DateTime.now();
      _lastPresenceTouch = DateTime.now();
      setState(() {
        _currentUserRole = resolvedRole;
        _isAuthenticated = true;
      });
      if (resolvedRole == AppUserRole.admin) {
        backendService.setAdminOnline();
      }
    } catch (error) {
      debugPrint('Failed to initialize Firebase session: $error');
      _activeSessionUid = null;
      if (!mounted) return;
      setState(() => _isAuthenticated = false);
    } finally {
      if (mounted) {
        setState(() => _authLoading = false);
      }
    }
  }

  Future<void> _handleLogout() async {
    _activeSessionUid = null;
    backendService.setActiveChat(null);
    await backendService.stopSession();
    try {
      await firebaseService.auth.signOut();
    } catch (error) {
      debugPrint('Sign out failed: $error');
    }
    try {
      await firebaseService.googleSignIn.signOut();
    } catch (_) {
      // Ignore Google session sign-out cleanup error
    }
    if (!mounted) return;
    setState(() => _isAuthenticated = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartFit Wellness',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _bumpInteraction(),
        onPointerMove: (_) => _bumpInteraction(),
        child: Scaffold(
          backgroundColor: AppColors.bgOuter,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWideScreen = constraints.maxWidth >= 768;

              final showAuthScreen = !_isAuthenticated && !_authLoading;

              final statusHeader = Container(
                height: showAuthScreen ? 36 : 40,
                decoration: showAuthScreen
                    ? null
                    : const BoxDecoration(
                        color: AppColors.bgHeader,
                        border: Border(
                          bottom: BorderSide(color: AppColors.borderDark),
                        ),
                      ),
                padding: EdgeInsets.symmetric(
                  horizontal: showAuthScreen ? 18 : 28,
                ).copyWith(top: showAuthScreen ? 8 : 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _currentTime,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: AppColors.textBright,
                      ),
                    ),
                    if (constraints.maxWidth >= 420 && _isAuthenticated)
                      Container(
                        width: 96,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        padding: const EdgeInsets.only(right: 8),
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.bgBase.withAlpha(204),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    Text(
                      'SmartFit',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: showAuthScreen
                            ? AppColors.textMuted
                            : AppColors.accentLight,
                      ),
                    ),
                  ],
                ),
              );

              final mainContent = Container(
                width: double.infinity,
                color: AppColors.bgDeep,
                child: _authLoading
                    ? const _ConnectingLoadingView()
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: !_isAuthenticated
                            ? const KeyedSubtree(
                                key: ValueKey('auth_flow'),
                                child: WelcomeLoginScreen(),
                              )
                            : (_currentUserRole == AppUserRole.admin
                                ? KeyedSubtree(
                                    key: const ValueKey('admin_shell'),
                                    child: AdminAppShell(
                                      onLogout: _handleLogout,
                                    ),
                                  )
                                : KeyedSubtree(
                                    key: const ValueKey(
                                      'standard_user_shell',
                                    ),
                                    child: StandardUserShell(
                                      onLogout: _handleLogout,
                                    ),
                                  )),
                      ),
              );

              final appViewport = showAuthScreen
                  ? Stack(
                      children: [
                        Positioned.fill(child: mainContent),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(child: statusHeader),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        statusHeader,
                        // Strictly isolated role-based viewport
                        Expanded(child: mainContent),
                        // Native mobile home indicator bar
                        Container(
                          height: 20,
                          color: AppColors.bgBase,
                          alignment: Alignment.center,
                          child: Container(
                            width: 128,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.cardElevated.withAlpha(153),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ],
                    );

              if (!isWideScreen) {
                return SafeArea(child: appViewport);
              }

              // Desktop / tablet chassis frame with toggle
              final chassisMaxHeight = (constraints.maxHeight * 0.94)
                  .clamp(560.0, 880.0);

              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 384),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(30, 23, 22, 0.90),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.borderDark),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.smartphone_rounded,
                                    size: 14,
                                    color: AppColors.accentPrimary,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'SmartFit Mobile',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                ],
                              ),
                              InkWell(
                                onTap: () => setState(
                                  () => _isPhoneFrame = !_isPhoneFrame,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        _isPhoneFrame
                                            ? Icons.open_in_full_rounded
                                            : Icons.close_fullscreen_rounded,
                                        size: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _isPhoneFrame
                                            ? 'Full View'
                                            : 'Phone Frame',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Flexible(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: _isPhoneFrame ? 430 : 448,
                          height: _isPhoneFrame
                              ? chassisMaxHeight
                              : constraints.maxHeight - 80,
                          decoration: BoxDecoration(
                            color: AppColors.bgDeep,
                            borderRadius: BorderRadius.circular(
                              _isPhoneFrame ? 48 : 0,
                            ),
                            border: _isPhoneFrame
                                ? Border.all(
                                    color: AppColors.borderDark,
                                    width: 10,
                                  )
                                : null,
                            boxShadow: const [
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.65),
                                blurRadius: 48,
                                offset: Offset(0, 20),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              _isPhoneFrame ? 38 : 0,
                            ),
                            child: appViewport,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConnectingLoadingView extends StatefulWidget {
  const _ConnectingLoadingView();

  @override
  State<_ConnectingLoadingView> createState() => _ConnectingLoadingViewState();
}

class _ConnectingLoadingViewState extends State<_ConnectingLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
      lowerBound: 0.45,
      upperBound: 1.0,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _pulse,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
                      AppColors.cardElevated,
                      AppColors.accentPrimary,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color.fromRGBO(193, 160, 148, 0.30),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.35),
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.spa_rounded,
                  size: 24,
                  color: AppColors.textBright,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Connecting to SmartFit Wellness...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.accentLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

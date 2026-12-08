import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'image_viewer_modal.dart';
import 'pdf_viewer_modal.dart';
import 'standard_user_coach_chat.dart';
import 'standard_user_dashboard.dart';
import 'standard_user_reports_page.dart';

enum StandardUserTab { home, reports, sir }

const String _kAdminChatId = 'c_admin';

/// Standard user root shell with strictly 3 bottom tabs (Home, Reports, Sir)
/// and full-screen slide-over Sir Coach chat matching src/components/StandardUserShell.tsx.
class StandardUserShell extends StatefulWidget {
  final VoidCallback onLogout;

  const StandardUserShell({
    super.key,
    required this.onLogout,
  });

  @override
  State<StandardUserShell> createState() => _StandardUserShellState();
}

class _StandardUserShellState extends State<StandardUserShell>
    with WidgetsBindingObserver {
  StandardUserTab _activeTab = StandardUserTab.home;
  StandardUserTab _lastMainTab = StandardUserTab.home;

  SharedMedia? _activePdf;
  ImageViewerData? _activeImage;

  int _coachUnreadCount = 0;
  int _pendingReportsCount = 0;
  bool _isAppForeground = true;

  VoidCallback? _unsubscribe;
  Timer? _screenTimeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncBadges();
    _unsubscribe = backendService.subscribe(_syncBadges);
    _screenTimeTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _tickScreenTime(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unsubscribe?.call();
    _screenTimeTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppForeground = state == AppLifecycleState.resumed;
  }

  void _syncBadges() {
    if (!mounted) return;
    final unread = backendService.getContactById(_kAdminChatId)?.unreadCount ?? 0;
    final pending = backendService
        .getAssignedReports()
        .where((r) => r.status == ReportStatus.pending)
        .length;
    if (unread != _coachUnreadCount || pending != _pendingReportsCount) {
      setState(() {
        _coachUnreadCount = unread;
        _pendingReportsCount = pending;
      });
    }
  }

  void _tickScreenTime() {
    if (!_isAppForeground) return;
    final area = switch (_activeTab) {
      StandardUserTab.sir => 'chat',
      StandardUserTab.reports => 'reports',
      StandardUserTab.home => 'dashboard',
    };
    backendService.incrementScreenTime(area, 15);
  }

  void _handleSwitchTab(StandardUserTab tab) {
    if (tab == _activeTab) return;
    sounds.playTap();
    setState(() {
      if (tab == StandardUserTab.home || tab == StandardUserTab.reports) {
        _lastMainTab = tab;
      }
      _activeTab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final showReports = _activeTab == StandardUserTab.reports ||
        (_activeTab == StandardUserTab.sir &&
            _lastMainTab == StandardUserTab.reports);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Main Home / Reports viewport + permanently pinned 3-tab bottom bar
        Column(
          children: [
            Expanded(
              child: showReports
                  ? const StandardUserReportsPage()
                  : StandardUserDashboard(onLogout: widget.onLogout),
            ),
            Container(
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFF181211),
                border: Border(
                  top: BorderSide(color: AppColors.borderWarm),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavTabButton(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home',
                    isActive: _activeTab == StandardUserTab.home,
                    onTap: () => _handleSwitchTab(StandardUserTab.home),
                  ),
                  _NavTabButton(
                    icon: Icons.assignment_outlined,
                    activeIcon: Icons.assignment_rounded,
                    label: 'Reports',
                    isActive: _activeTab == StandardUserTab.reports,
                    badgeCount: _pendingReportsCount,
                    badgeBgColor: const Color(0xFFE3A06B),
                    badgeTextColor: AppColors.bgDeep,
                    onTap: () => _handleSwitchTab(StandardUserTab.reports),
                  ),
                  _NavTabButton(
                    icon: Icons.chat_bubble_outline_rounded,
                    activeIcon: Icons.chat_bubble_rounded,
                    label: 'Sir',
                    isActive: _activeTab == StandardUserTab.sir,
                    badgeCount: _coachUnreadCount,
                    badgeBgColor: AppColors.accentPrimary,
                    badgeTextColor: AppColors.textBright,
                    onTap: () => _handleSwitchTab(StandardUserTab.sir),
                  ),
                ],
              ),
            ),
          ],
        ),

        // Full-Screen Slide-Over Sir Coach Chat View (no overlapping bottom nav)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 140),
          transitionBuilder: (child, animation) {
            final offset = Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOut),
            );
            return SlideTransition(position: offset, child: child);
          },
          child: _activeTab == StandardUserTab.sir
              ? KeyedSubtree(
                  key: const ValueKey('user_sir_chat_screen'),
                  child: Container(
                    color: AppColors.bgDeep,
                    child: StandardUserCoachChat(
                      onBack: () => _handleSwitchTab(_lastMainTab),
                      onOpenPdf: (pdf) => setState(() => _activePdf = pdf),
                      onOpenImage: (url, title) => setState(
                        () => _activeImage = ImageViewerData(
                          url: url,
                          title: title,
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        if (_activePdf != null)
          PdfViewerModal(
            media: _activePdf,
            onClose: () => setState(() => _activePdf = null),
          ),

        if (_activeImage != null)
          ImageViewerModal(
            image: _activeImage,
            onClose: () => setState(() => _activeImage = null),
          ),
      ],
    );
  }
}

class _NavTabButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final int badgeCount;
  final Color? badgeBgColor;
  final Color? badgeTextColor;
  final VoidCallback onTap;

  const _NavTabButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    this.badgeCount = 0,
    this.badgeBgColor,
    this.badgeTextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fgColor =
        isActive ? AppColors.textBright : const Color(0xFF8F7972);

    return Expanded(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120, minHeight: 48),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: isActive ? 1.1 : 1.0,
                      duration: const Duration(milliseconds: 150),
                      child: Icon(
                        isActive ? activeIcon : icon,
                        size: 20,
                        color: isActive ? const Color(0xFFD9C4BC) : fgColor,
                      ),
                    ),
                    if (badgeCount > 0)
                      Positioned(
                        top: -5,
                        right: -12,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBgColor ?? AppColors.accentPrimary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$badgeCount',
                            style: TextStyle(
                              fontSize: 9,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              color: badgeTextColor ?? AppColors.textBright,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: fgColor,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

String _formatDurationFromSeconds(int totalSeconds) {
  final safeSecs = totalSeconds < 0 ? 0 : totalSeconds;
  if (safeSecs < 60) {
    return '${safeSecs}s';
  }
  final totalMins = safeSecs ~/ 60;
  if (totalMins < 60) {
    return '${totalMins}m';
  }
  final hrs = totalMins ~/ 60;
  final remMins = totalMins % 60;
  return remMins > 0 ? '${hrs}h ${remMins}m' : '${hrs}h';
}

String _formatMinutesLabel(int totalMinutes) {
  final safeMins = totalMinutes < 0 ? 0 : totalMinutes;
  if (safeMins < 60) return '${safeMins}m';
  final hrs = safeMins ~/ 60;
  final rem = safeMins % 60;
  return rem > 0 ? '${hrs}h ${rem}m' : '${hrs}h';
}

class _SectionMetric {
  final String id;
  final String label;
  final int seconds;
  final Color color;
  final IconData icon;

  const _SectionMetric({
    required this.id,
    required this.label,
    required this.seconds,
    required this.color,
    required this.icon,
  });
}

/// Standard user Home tab featuring Screen Time breakdown card, interactive details modal,
/// and Profile & Settings drawer matching src/components/StandardUserDashboard.tsx.
class StandardUserDashboard extends StatefulWidget {
  final VoidCallback onLogout;

  const StandardUserDashboard({
    super.key,
    required this.onLogout,
  });

  @override
  State<StandardUserDashboard> createState() => _StandardUserDashboardState();
}

class _StandardUserDashboardState extends State<StandardUserDashboard> {
  late UserProfile _user;
  late UserScreenTimeState _screenTime;

  bool _showScreenTimeModal = false;
  bool _showSettingsDrawer = false;
  bool _profileSavedToast = false;
  String? _toastMessage;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  VoidCallback? _unsubscribe;
  Timer? _toastTimer;
  Timer? _savedFeedbackTimer;

  @override
  void initState() {
    super.initState();
    _user = backendService.getUser();
    _screenTime = backendService.getScreenTimeState();
    _nameController.text = _user.name;
    _phoneController.text = _user.phone;
    _unsubscribe = backendService.subscribe(_syncState);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _toastTimer?.cancel();
    _savedFeedbackTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _syncState() {
    if (!mounted) return;
    setState(() {
      _user = backendService.getUser();
      _screenTime = backendService.getScreenTimeState();
    });
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  void _openSettingsDrawer() {
    sounds.playTap();
    setState(() {
      _nameController.text = _user.name;
      _phoneController.text = _user.phone;
      _profileSavedToast = false;
      _showSettingsDrawer = true;
    });
  }

  void _handleSaveProfile() {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) return;

    try {
      sounds.playChime();
      backendService.updateUser(
        name: trimmedName,
        phone: _phoneController.text.trim(),
      );
      _savedFeedbackTimer?.cancel();
      setState(() => _profileSavedToast = true);
      _savedFeedbackTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) {
          setState(() => _profileSavedToast = false);
        }
      });
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to update profile');
    }
  }

  void _handleToggleFocusReminder() {
    sounds.playTap();
    final next = !_screenTime.focusReminderEnabled;
    backendService.updateScreenTimeConfig(focusReminderEnabled: next);
    _showToast(next ? 'Screen break alerts enabled' : 'Screen break alerts muted');
  }

  void _handleChangeGoal(int goalMinutes) {
    sounds.playTap();
    backendService.updateScreenTimeConfig(dailyLimitMinutes: goalMinutes);
  }

  @override
  Widget build(BuildContext context) {
    final firstName = _user.name.trim().isNotEmpty
        ? _user.name.trim().split(RegExp(r'\s+')).first
        : 'Member';

    final totalSecondsToday = math.max(0, _screenTime.totalSecondsToday);
    final dailyGoalMins = math.max(15, _screenTime.dailyLimitMinutes);
    final dailyGoalSecs = dailyGoalMins * 60;
    final goalProgressPct =
        ((totalSecondsToday / dailyGoalSecs) * 100).round().clamp(0, 100);

    final sections = [
      _SectionMetric(
        id: 'dashboard',
        label: 'Home & Tracking',
        seconds: _screenTime.breakdownSeconds.dashboard,
        color: const Color(0xFFE3A06B),
        icon: Icons.home_outlined,
      ),
      _SectionMetric(
        id: 'reports',
        label: 'Reports & Submissions',
        seconds: _screenTime.breakdownSeconds.reports,
        color: const Color(0xFF8FC18B),
        icon: Icons.description_outlined,
      ),
      _SectionMetric(
        id: 'chat',
        label: 'Sir Coaching Chat',
        seconds: _screenTime.breakdownSeconds.chat,
        color: AppColors.accentLight,
        icon: Icons.chat_bubble_outline_rounded,
      ),
    ]..sort((a, b) => b.seconds.compareTo(a.seconds));

    final maxSectionSeconds = math.max(1, sections.first.seconds);
    final activeMatches = sections.where((s) => s.seconds > 0).toList();
    final mostActiveSection = activeMatches.isNotEmpty ? activeMatches.first : null;

    return Container(
      color: AppColors.bgDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Sticky Top Header
              Container(
                constraints: const BoxConstraints(minHeight: 58),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.bgHeader,
                  border: Border(
                    bottom: BorderSide(
                      color: Color.fromRGBO(255, 255, 255, 0.1),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Smart Fit',
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: AppColors.textBright,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Welcome Back, $firstName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        size: 20,
                        color: AppColors.accentLight,
                      ),
                      tooltip: 'Open menu',
                      color: AppColors.cardDark,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: AppColors.borderWarm),
                      ),
                      onOpened: () => sounds.playTap(),
                      onSelected: (value) {
                        if (value == 'settings') {
                          _openSettingsDrawer();
                        } else if (value == 'logout') {
                          sounds.playTap();
                          widget.onLogout();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem<String>(
                          value: 'settings',
                          child: Row(
                            children: [
                              Icon(
                                Icons.settings_outlined,
                                size: 16,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Settings',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textBright,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(height: 1),
                        const PopupMenuItem<String>(
                          value: 'logout',
                          child: Row(
                            children: [
                              Icon(
                                Icons.logout_rounded,
                                size: 16,
                                color: Color(0xFFFCA5A5),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Sign Out',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFFFCA5A5),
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

              // Main Scrollable Home Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Interactive Screen Time Card
                      Material(
                        color: AppColors.cardDark,
                        borderRadius: BorderRadius.circular(16),
                        elevation: 4,
                        shadowColor: const Color.fromRGBO(0, 0, 0, 0.35),
                        child: InkWell(
                          onTap: () {
                            sounds.playTap();
                            setState(() => _showScreenTimeModal = true);
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color.fromRGBO(193, 160, 148, 0.2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Card Header
                                Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: AppColors.cardSurface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color.fromRGBO(
                                            96,
                                            67,
                                            61,
                                            0.5,
                                          ),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.monitor_heart_outlined,
                                        size: 20,
                                        color: Color(0xFFE3A06B),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Screen Time',
                                            style: GoogleFonts.outfit(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textBright,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            "Tap to view today's Smart Fit activity breakdown",
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Details',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.accentLight,
                                          ),
                                        ),
                                        SizedBox(width: 2),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 16,
                                          color: AppColors.accentLight,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // Total Today Summary + Segmented Bar
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgHeader,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        58,
                                        45,
                                        43,
                                        0.8,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              Text(
                                                _formatDurationFromSeconds(
                                                  totalSecondsToday,
                                                ),
                                                style: GoogleFonts.outfit(
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textBright,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'today · goal ${_formatMinutesLabel(dailyGoalMins)}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            '$goalProgressPct%',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.accentLight,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),

                                      // Segmented Bar
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: Container(
                                          height: 10,
                                          color: AppColors.bgOuter,
                                          child: totalSecondsToday > 0
                                              ? Row(
                                                  children: sections
                                                      .where(
                                                        (s) => s.seconds > 0,
                                                      )
                                                      .map((sec) {
                                                    final flex = math.max(
                                                      4,
                                                      ((sec.seconds /
                                                                  totalSecondsToday) *
                                                              100)
                                                          .round(),
                                                    );
                                                    return Expanded(
                                                      flex: flex,
                                                      child: Container(
                                                        margin: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 0.5,
                                                        ),
                                                        color: sec.color,
                                                      ),
                                                    );
                                                  }).toList(),
                                                )
                                              : Container(
                                                  color:
                                                      const Color(0xFF241B1A),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _screenTime.dateKey,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                          Text(
                                            _screenTime.focusReminderEnabled
                                                ? 'Break alerts on'
                                                : 'Alerts muted',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Activity Areas Breakdown
                                const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "Today's Activity",
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                    Text(
                                      'Live session tracker',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ...sections.map((sec) {
                                  final sharePct = totalSecondsToday > 0
                                      ? ((sec.seconds / totalSecondsToday) * 100)
                                          .round()
                                      : 0;
                                  final barFraction = sec.seconds > 0
                                      ? math.max(
                                          0.06,
                                          sec.seconds / maxSectionSeconds,
                                        )
                                      : 0.0;

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: sec.color.withAlpha(34),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: const Color.fromRGBO(
                                                255,
                                                255,
                                                255,
                                                0.1,
                                              ),
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            sec.icon,
                                            size: 15,
                                            color: sec.color,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      sec.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color:
                                                            AppColors.textBright,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    _formatDurationFromSeconds(
                                                      sec.seconds,
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Color(0xFFD8C4BC),
                                                      fontFeatures: [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                child: Container(
                                                  height: 6,
                                                  color: AppColors.bgOuter,
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: FractionallySizedBox(
                                                    widthFactor:
                                                        barFraction.clamp(0, 1),
                                                    child: Container(
                                                      color: sec.color,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          width: 32,
                                          child: Text(
                                            '$sharePct%',
                                            textAlign: TextAlign.right,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF8F7972),
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Toast Overlay
          if (_toastMessage != null)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color.fromRGBO(193, 160, 148, 0.3),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.45),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      _toastMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textBright,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Detailed Screen Time Modal
          if (_showScreenTimeModal)
            _buildScreenTimeModal(
              context: context,
              totalSecondsToday: totalSecondsToday,
              dailyGoalMins: dailyGoalMins,
              goalProgressPct: goalProgressPct,
              sections: sections,
              maxSectionSeconds: maxSectionSeconds,
              mostActiveSection: mostActiveSection,
            ),

          // Profile & Settings Drawer
          if (_showSettingsDrawer) _buildSettingsDrawer(context),
        ],
      ),
    );
  }

  Widget _buildScreenTimeModal({
    required BuildContext context,
    required int totalSecondsToday,
    required int dailyGoalMins,
    required int goalProgressPct,
    required List<_SectionMetric> sections,
    required int maxSectionSeconds,
    required _SectionMetric? mostActiveSection,
  }) {
    final screen = MediaQuery.of(context).size;
    final isWide = screen.width >= 600;

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () => setState(() => _showScreenTimeModal = false),
          child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
        ),
        Align(
          alignment: isWide ? Alignment.center : Alignment.bottomCenter,
          child: Padding(
            padding: isWide ? const EdgeInsets.all(16) : EdgeInsets.zero,
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 430,
                  maxHeight:
                      isWide ? screen.height * 0.88 : screen.height * 0.85,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: isWide
                        ? BorderRadius.circular(24)
                        : const BorderRadius.vertical(top: Radius.circular(24)),
                    border: Border.all(
                      color: const Color.fromRGBO(96, 67, 61, 0.7),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.55),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // Modal Header
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.cardSurface),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.cardSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.cardElevated,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.bar_chart_rounded,
                                size: 20,
                                color: Color(0xFFE3A06B),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Screen Time Details',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                  const Text(
                                    "Today's measured Smart Fit session activity",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                sounds.playTap();
                                setState(() => _showScreenTimeModal = false);
                              },
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: AppColors.accentLight,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Body
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Hero Card
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.cardDark,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.borderWarm,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'TOTAL SCREEN TIME TODAY',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.6,
                                                  color: AppColors.accentLight,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatDurationFromSeconds(
                                                  totalSecondsToday,
                                                ),
                                                style: GoogleFonts.outfit(
                                                  fontSize: 30,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textBright,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        InkWell(
                                          onTap: _handleToggleFocusReminder,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Container(
                                            constraints: const BoxConstraints(
                                              minHeight: 34,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _screenTime
                                                      .focusReminderEnabled
                                                  ? AppColors.cardSurface
                                                  : AppColors.bgHeader,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: _screenTime
                                                        .focusReminderEnabled
                                                    ? const Color.fromRGBO(
                                                        193,
                                                        160,
                                                        148,
                                                        0.35,
                                                      )
                                                    : AppColors.borderWarm,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _screenTime
                                                          .focusReminderEnabled
                                                      ? Icons
                                                          .notifications_active_outlined
                                                      : Icons
                                                          .notifications_off_outlined,
                                                  size: 14,
                                                  color: _screenTime
                                                          .focusReminderEnabled
                                                      ? const Color(0xFFE3A06B)
                                                      : const Color(0xFF8F7972),
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  _screenTime
                                                          .focusReminderEnabled
                                                      ? 'Alerts On'
                                                      : 'Muted',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: _screenTime
                                                            .focusReminderEnabled
                                                        ? AppColors.textBright
                                                        : const Color(
                                                            0xFF8F7972,
                                                          ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Daily Budget Bar
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        height: 10,
                                        color: AppColors.bgOuter,
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor:
                                              (goalProgressPct / 100.0)
                                                  .clamp(0.0, 1.0),
                                          child: Container(
                                            color: const Color(0xFFE3A06B),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Daily Goal: ${_formatMinutesLabel(dailyGoalMins)}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                        Text(
                                          '$goalProgressPct% used',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Quick Metrics
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: AppColors.bgHeader,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: AppColors.borderWarm,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Top Section Today',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  mostActiveSection?.label ??
                                                      'No activity yet',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.textBright,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: AppColors.bgHeader,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: AppColors.borderWarm,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Session Date',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _screenTime.dateKey,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.accentLight,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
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
                              const SizedBox(height: 16),

                              // Time by Section
                              const Text(
                                'TIME BY SECTION',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...sections.map((sec) {
                                final sharePct = totalSecondsToday > 0
                                    ? ((sec.seconds / totalSecondsToday) * 100)
                                        .round()
                                    : 0;
                                final barFactor = sec.seconds > 0
                                    ? math.max(
                                        0.05,
                                        sec.seconds / maxSectionSeconds,
                                      )
                                    : 0.0;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardDark,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.borderWarm,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: sec.color.withAlpha(34),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: const Color.fromRGBO(
                                                  255,
                                                  255,
                                                  255,
                                                  0.1,
                                                ),
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              sec.icon,
                                              size: 16,
                                              color: sec.color,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  sec.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.textBright,
                                                  ),
                                                ),
                                                Text(
                                                  "$sharePct% of today's session",
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            _formatDurationFromSeconds(
                                              sec.seconds,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textBright,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: Container(
                                          height: 8,
                                          color: AppColors.bgOuter,
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor:
                                                barFactor.clamp(0.0, 1.0),
                                            child: Container(color: sec.color),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 8),

                              // Daily Limit Goal Selector
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.cardDark,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.borderWarm,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.schedule_rounded,
                                          size: 14,
                                          color: AppColors.accentLight,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Daily Goal',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [30, 45, 60, 90].map((mins) {
                                        final selected = dailyGoalMins == mins;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            left: 6,
                                          ),
                                          child: InkWell(
                                            onTap: () =>
                                                _handleChangeGoal(mins),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? AppColors.accentPrimary
                                                    : AppColors.bgHeader,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: selected
                                                    ? null
                                                    : Border.all(
                                                        color:
                                                            AppColors.borderWarm,
                                                      ),
                                              ),
                                              child: Text(
                                                '${mins}m',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: selected
                                                      ? AppColors.textBright
                                                      : AppColors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Modal Footer
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.bgHeader,
                          border: Border(
                            top: BorderSide(color: AppColors.cardSurface),
                          ),
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () {
                              sounds.playTap();
                              setState(() => _showScreenTimeModal = false);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentPrimary,
                              foregroundColor: AppColors.textBright,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Done',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsDrawer(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () => setState(() => _showSettingsDrawer = false),
          child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 430,
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF221A19),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(
                    top: BorderSide(
                      color: Color.fromRGBO(255, 255, 255, 0.1),
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.55),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.cardElevated,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Profile & Settings',
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textBright,
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                setState(() => _showSettingsDrawer = false),
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _SettingsFieldLabel(
                        icon: Icons.person_outline_rounded,
                        label: 'Display Name',
                      ),
                      const SizedBox(height: 4),
                      _SettingsInput(
                        controller: _nameController,
                        maxLength: 120,
                      ),
                      const SizedBox(height: 14),
                      _SettingsFieldLabel(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email ID',
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161110),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color.fromRGBO(58, 45, 43, 0.7),
                          ),
                        ),
                        child: Text(
                          _user.email,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SettingsFieldLabel(
                        icon: Icons.phone_outlined,
                        label: 'Phone Number',
                      ),
                      const SizedBox(height: 4),
                      _SettingsInput(
                        controller: _phoneController,
                        maxLength: 40,
                        hintText: '+1 (555) 000-0000',
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                onPressed: _handleSaveProfile,
                                icon: _profileSavedToast
                                    ? const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 16,
                                      )
                                    : const SizedBox.shrink(),
                                label: Text(
                                  _profileSavedToast ? 'Saved' : 'Save Changes',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accentPrimary,
                                  foregroundColor: AppColors.textBright,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                sounds.playTap();
                                setState(() => _showSettingsDrawer = false);
                                widget.onLogout();
                              },
                              icon: const Icon(Icons.logout_rounded, size: 16),
                              label: const Text(
                                'Sign Out',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: const Color(0xFF2A1D1C),
                                foregroundColor: const Color(0xFFFCA5A5),
                                side: const BorderSide(
                                  color: Color.fromRGBO(127, 29, 29, 0.4),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsFieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SettingsFieldLabel({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.accentLight),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFFD8C4BC),
          ),
        ),
      ],
    );
  }
}

class _SettingsInput extends StatelessWidget {
  final TextEditingController controller;
  final int maxLength;
  final String? hintText;
  final TextInputType? keyboardType;

  const _SettingsInput({
    required this.controller,
    required this.maxLength,
    this.hintText,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: maxLength,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 14, color: AppColors.textBright),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: AppColors.bgDeep,
        hintText: hintText,
        hintStyle: const TextStyle(color: AppColors.textDim),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderWarm),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderWarm),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accentLight),
        ),
      ),
    );
  }
}

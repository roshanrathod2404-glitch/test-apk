import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import '../utils/wallpaper_styles.dart';

/// Admin settings & preferences menu matching src/components/SettingsMenuScreen.tsx.
class SettingsMenuScreen extends StatefulWidget {
  final VoidCallback onBack;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;

  const SettingsMenuScreen({
    super.key,
    required this.onBack,
    required this.onNavigate,
    required this.onLogout,
  });

  @override
  State<SettingsMenuScreen> createState() => _SettingsMenuScreenState();
}

class _SettingsMenuScreenState extends State<SettingsMenuScreen> {
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _unsubscribe = backendService.subscribe(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    super.dispose();
  }

  ImageProvider? _resolveAvatarProvider(String? rawUrl) {
    final safe = sanitizeMediaUrl(rawUrl, MediaUrlContext.avatar);
    if (safe.isEmpty) return null;
    if (safe.startsWith('data:image/')) {
      final comma = safe.indexOf(',');
      if (comma > 0) {
        try {
          return MemoryImage(base64Decode(safe.substring(comma + 1)));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    if (safe.startsWith('https://')) {
      return NetworkImage(safe);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = backendService.getUser();
    final wallpaper = backendService.getChatWallpaper();
    final contacts = backendService.getContacts();
    final blockedCount = contacts.where((c) => c.isBlocked).length;
    final remindersCount =
        backendService.getReminders().where((r) => r.isEnabled).length;
    final disappearingActiveCount =
        contacts.where((c) => c.disappearingConfig?.enabled == true).length;

    final activeWallpaperName = wallpaper.type == WallpaperType.custom
        ? 'Custom Image'
        : resolveWallpaperPreset(wallpaper.presetId).name;

    final avatarProvider = _resolveAvatarProvider(user.avatar);
    final initials = user.name.trim().isNotEmpty
        ? (user.name.trim().length >= 2
            ? user.name.trim().substring(0, 2)
            : user.name.trim())
        : 'SF';

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: Column(
        children: [
          // Sticky Header
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: const BoxDecoration(
              color: Color.fromRGBO(30, 23, 22, 0.85),
              border: Border(
                bottom: BorderSide(color: Color.fromRGBO(255, 255, 255, 0.10)),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        sounds.playTap();
                        widget.onBack();
                      },
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: AppColors.textBright,
                      ),
                      tooltip: 'Back',
                    ),
                    const Text(
                      'Settings & Preferences',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: AppColors.textBright,
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),

          // Scrollable Body
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // User Quick Glance Card
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: InkWell(
                              onTap: () {
                                sounds.playTap();
                                widget.onNavigate('profile');
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.cardDark,
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: AppColors.borderWarm),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color.fromRGBO(0, 0, 0, 0.25),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppColors.cardElevDark,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.borderHighlight,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      alignment: Alignment.center,
                                      child: avatarProvider != null
                                          ? Image(
                                              image: avatarProvider,
                                              width: 48,
                                              height: 48,
                                              fit: BoxFit.cover,
                                            )
                                          : Text(
                                              initials,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textBright,
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            user.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textBright,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            user.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          if (user.wellnessGoal.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              user.wellnessGoal,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color.fromRGBO(
                                                  168,
                                                  144,
                                                  134,
                                                  0.80,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Wellness Controls Section
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding:
                                      EdgeInsets.only(left: 4, bottom: 10),
                                  child: Text(
                                    'WELLNESS CONTROLS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.cardDark,
                                    borderRadius: BorderRadius.circular(16),
                                    border:
                                        Border.all(color: AppColors.borderWarm),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color.fromRGBO(0, 0, 0, 0.25),
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      _SettingsMenuItemRow(
                                        icon: Icons.notifications_none_rounded,
                                        title: 'Reminders',
                                        subtitle:
                                            'Custom time-bound AM/PM schedules',
                                        badge: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.bgHeader,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: AppColors.borderWarm,
                                            ),
                                          ),
                                          child: Text(
                                            '$remindersCount active',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              color: Color(0xFFD8C4BC),
                                            ),
                                          ),
                                        ),
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onNavigate('reminders');
                                        },
                                      ),
                                      const Divider(
                                        height: 1,
                                        color:
                                            Color.fromRGBO(53, 40, 38, 0.40),
                                      ),
                                      _SettingsMenuItemRow(
                                        icon: Icons.timer_outlined,
                                        title: 'Disappearing Messages',
                                        subtitle:
                                            'Per-contact auto-deletion timeframes',
                                        badge: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: disappearingActiveCount > 0
                                                ? const Color.fromRGBO(
                                                    145,
                                                    107,
                                                    96,
                                                    0.70,
                                                  )
                                                : AppColors.bgHeader,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: AppColors.borderWarm,
                                            ),
                                          ),
                                          child: Text(
                                            '$disappearingActiveCount active',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              color:
                                                  disappearingActiveCount > 0
                                                      ? AppColors.textBright
                                                      : const Color(0xFFD8C4BC),
                                            ),
                                          ),
                                        ),
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onNavigate(
                                            'disappearing_overview',
                                          );
                                        },
                                      ),
                                      const Divider(
                                        height: 1,
                                        color:
                                            Color.fromRGBO(53, 40, 38, 0.40),
                                      ),
                                      _SettingsMenuItemRow(
                                        icon: Icons.person_off_outlined,
                                        title: 'Block People',
                                        subtitle:
                                            'Manage blocked users & spam prevention',
                                        badge: blockedCount > 0
                                            ? Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color.fromRGBO(
                                                    69,
                                                    10,
                                                    10,
                                                    0.60,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: const Color.fromRGBO(
                                                      127,
                                                      29,
                                                      29,
                                                      0.40,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  '$blockedCount',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontFamily: 'monospace',
                                                    color: Color(0xFFFCA5A5),
                                                  ),
                                                ),
                                              )
                                            : null,
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onNavigate('block_people');
                                        },
                                      ),
                                      const Divider(
                                        height: 1,
                                        color:
                                            Color.fromRGBO(53, 40, 38, 0.40),
                                      ),
                                      _SettingsMenuItemRow(
                                        icon: Icons.palette_outlined,
                                        title: 'Chat Wallpaper & Theme',
                                        subtitle:
                                            'Aesthetic earth patterns & custom photos',
                                        badge: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 110,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.bgHeader,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: AppColors.borderWarm,
                                              ),
                                            ),
                                            child: Text(
                                              activeWallpaperName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontFamily: 'monospace',
                                                color: Color(0xFFD8C4BC),
                                              ),
                                            ),
                                          ),
                                        ),
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onNavigate('wallpaper');
                                        },
                                      ),
                                      const Divider(
                                        height: 1,
                                        color:
                                            Color.fromRGBO(53, 40, 38, 0.40),
                                      ),
                                      _SettingsMenuItemRow(
                                        icon: Icons.person_outline_rounded,
                                        title: 'Edit Profile',
                                        subtitle:
                                            'Display name, status/bio & photo avatar',
                                        badge: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.bgHeader,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: AppColors.borderWarm,
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 12,
                                                color: Color(0xFFD8C4BC),
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                'Edit',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                  color: Color(0xFFD8C4BC),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onNavigate('profile');
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),

                          // Account & Support Actions
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                            child: Column(
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      sounds.playTap();
                                      widget.onLogout();
                                    },
                                    icon: const Icon(
                                      Icons.logout_rounded,
                                      size: 16,
                                      color: Color(0xFFFCA5A5),
                                    ),
                                    label: Text(
                                      'Sign Out of ${user.email}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFFCA5A5),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2A1D1C),
                                      side: const BorderSide(
                                        color:
                                            Color.fromRGBO(127, 29, 29, 0.40),
                                      ),
                                      minimumSize: const Size.fromHeight(44),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  'SmartFit Wellness',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary
                                        .withAlpha(178),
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
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuItemRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? badge;
  final VoidCallback onTap;

  const _SettingsMenuItemRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.cardElevDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderHighlight),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 20, color: AppColors.accentLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textBright,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge != null) ...[
                  badge!,
                  const SizedBox(width: 8),
                ],
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

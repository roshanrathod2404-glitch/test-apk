import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'voice_message_player.dart';

enum CoachDetailsTab { info, media }

enum _CoachMediaCategory { visual, docs, audio }

/// Slide-over Coach Details & Shared Media sheet for Standard Users,
/// matching src/components/StandardUserCoachDetailsModal.tsx.
class StandardUserCoachDetailsModal extends StatefulWidget {
  final Contact? coach;
  final AdminActivityState adminActivity;
  final List<ChatMessage> messages;
  final CoachDetailsTab initialTab;
  final VoidCallback onClose;
  final VoidCallback onOpenWallpaper;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const StandardUserCoachDetailsModal({
    super.key,
    required this.coach,
    required this.adminActivity,
    required this.messages,
    this.initialTab = CoachDetailsTab.info,
    required this.onClose,
    required this.onOpenWallpaper,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<StandardUserCoachDetailsModal> createState() =>
      _StandardUserCoachDetailsModalState();
}

class _StandardUserCoachDetailsModalState
    extends State<StandardUserCoachDetailsModal> {
  late CoachDetailsTab _activeTab;
  _CoachMediaCategory _mediaCategory = _CoachMediaCategory.visual;
  late AdminActivityState _liveActivity;
  int _nowTick = DateTime.now().millisecondsSinceEpoch;

  VoidCallback? _unsubscribe;
  Timer? _tickTimer;
  String? _expandedAudioId;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _liveActivity = widget.adminActivity;
    _unsubscribe = backendService.subscribe(_syncActivity);
    _tickTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _syncActivity();
    });
  }

  @override
  void didUpdateWidget(covariant StandardUserCoachDetailsModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adminActivity.isOnline != widget.adminActivity.isOnline ||
        oldWidget.adminActivity.lastActiveAt !=
            widget.adminActivity.lastActiveAt) {
      _liveActivity = widget.adminActivity;
    }
  }

  void _syncActivity() {
    if (!mounted) return;
    setState(() {
      _liveActivity = backendService.getAdminActivity();
      _nowTick = DateTime.now().millisecondsSinceEpoch;
    });
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _tickTimer?.cancel();
    super.dispose();
  }

  Widget _buildCoachAvatar() {
    final safeAvatar =
        sanitizeMediaUrl(widget.coach?.avatar, MediaUrlContext.avatar);
    if (safeAvatar.startsWith('data:image/')) {
      final commaIdx = safeAvatar.indexOf(',');
      if (commaIdx > 0) {
        try {
          final bytes = base64Decode(safeAvatar.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: 96,
            height: 96,
            errorBuilder: (_, __, ___) => const Text('S'),
          );
        } catch (_) {}
      }
    } else if (safeAvatar.startsWith('https://')) {
      return Image.network(
        safeAvatar,
        fit: BoxFit.cover,
        width: 96,
        height: 96,
        errorBuilder: (_, __, ___) => const Text('S'),
      );
    }

    return const Text(
      'S',
      style: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AppColors.textBright,
      ),
    );
  }

  Widget _buildMediaThumbnail(SharedMedia item) {
    final safeUrl = sanitizeMediaUrl(
      item.url,
      item.type == MediaType.video
          ? MediaUrlContext.video
          : MediaUrlContext.image,
    );

    if (item.type == MediaType.image) {
      if (safeUrl.startsWith('data:image/')) {
        final commaIdx = safeUrl.indexOf(',');
        if (commaIdx > 0) {
          try {
            final bytes = base64Decode(safeUrl.substring(commaIdx + 1));
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const _BrokenThumb(),
            );
          } catch (_) {
            return const _BrokenThumb();
          }
        }
      } else if (safeUrl.startsWith('https://')) {
        return Image.network(
          safeUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const _BrokenThumb(),
        );
      }
      return const _BrokenThumb();
    }

    // Video tile (launch externally when HTTPS URL is present)
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Color.fromRGBO(145, 107, 96, 0.85),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.play_arrow_rounded,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openVideo(SharedMedia item) async {
    final safeUrl = sanitizeMediaUrl(item.url, MediaUrlContext.video);
    if (safeUrl.startsWith('https://')) {
      final uri = Uri.tryParse(safeUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusText = formatAdminLastSeen(_liveActivity, _nowTick);
    final sharedItems = widget.messages
        .map((m) => m.media)
        .whereType<SharedMedia>()
        .toList();

    final visualMedia = sharedItems
        .where(
          (m) =>
              (m.type == MediaType.image || m.type == MediaType.video) &&
              m.url.isNotEmpty,
        )
        .toList();
    final documentMedia = sharedItems
        .where(
          (m) =>
              m.type == MediaType.pdf ||
              m.type == MediaType.document ||
              m.type == MediaType.file,
        )
        .toList();
    final audioMedia =
        sharedItems.where((m) => m.type == MediaType.audio).toList();

    final phone = widget.coach?.phone ?? '';
    final actualName = widget.coach?.actualName ?? '';

    return Material(
      color: AppColors.bgDeep,
      child: Column(
        children: [
          // Header
          Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.bgHeader,
              border: Border(
                bottom: BorderSide(
                  color: Color.fromRGBO(255, 255, 255, 0.1),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      sounds.playTap();
                      widget.onClose();
                    },
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: AppColors.accentLight,
                    ),
                    tooltip: 'Back to chat',
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Contact Info',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textBright,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Scrollable Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Coach Profile Card
                  const SizedBox(height: 8),
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color.fromRGBO(193, 160, 148, 0.35),
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.45),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.center,
                          child: _buildCoachAvatar(),
                        ),
                        if (_liveActivity.isOnline)
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: const Color(0xFF8FC18B),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.bgDeep,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'Sir',
                          style: GoogleFonts.outfit(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textBright,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: _liveActivity.isOnline
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color: _liveActivity.isOnline
                                ? const Color(0xFF9BD196)
                                : AppColors.accentLight,
                          ),
                        ),
                        if (actualName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            actualName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2-Tab Section Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.cardDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderWarm),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _TabPillButton(
                            icon: Icons.person_outline_rounded,
                            label: 'Profile Details',
                            active: _activeTab == CoachDetailsTab.info,
                            onTap: () {
                              sounds.playTap();
                              setState(() => _activeTab = CoachDetailsTab.info);
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _TabPillButton(
                            icon: Icons.image_outlined,
                            label: 'Shared Media (${sharedItems.length})',
                            active: _activeTab == CoachDetailsTab.media,
                            onTap: () {
                              sounds.playTap();
                              setState(
                                () => _activeTab = CoachDetailsTab.media,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (_activeTab == CoachDetailsTab.info) ...[
                    // Phone Number Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardDark,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Phone Number',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                Text(
                                  phone.isNotEmpty ? phone : 'Not provided',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textBright,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick Action: Chat Wallpaper
                    InkWell(
                      onTap: () {
                        sounds.playTap();
                        widget.onOpenWallpaper();
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.cardSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.palette_outlined,
                                size: 16,
                                color: AppColors.accentLight,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Chat Wallpaper & Theme',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                  Text(
                                    'Customize chat background & contrast',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    // Media Sub-Tabs
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MediaFilterButton(
                          label: 'Photos & Videos (${visualMedia.length})',
                          active: _mediaCategory == _CoachMediaCategory.visual,
                          onTap: () {
                            sounds.playTap();
                            setState(
                              () =>
                                  _mediaCategory = _CoachMediaCategory.visual,
                            );
                          },
                        ),
                        _MediaFilterButton(
                          label: 'Docs (${documentMedia.length})',
                          active: _mediaCategory == _CoachMediaCategory.docs,
                          onTap: () {
                            sounds.playTap();
                            setState(
                              () => _mediaCategory = _CoachMediaCategory.docs,
                            );
                          },
                        ),
                        _MediaFilterButton(
                          label: 'Audio (${audioMedia.length})',
                          active: _mediaCategory == _CoachMediaCategory.audio,
                          onTap: () {
                            sounds.playTap();
                            setState(
                              () => _mediaCategory = _CoachMediaCategory.audio,
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (_mediaCategory == _CoachMediaCategory.visual)
                      visualMedia.isEmpty
                          ? const _EmptyMediaBox(
                              label: 'No shared photos or videos yet.',
                            )
                          : GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: visualMedia.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1,
                              ),
                              itemBuilder: (context, idx) {
                                final item = visualMedia[idx];
                                return GestureDetector(
                                  onTap: () {
                                    sounds.playTap();
                                    if (item.type == MediaType.image) {
                                      widget.onOpenImage(item.url, item.name);
                                    } else {
                                      unawaited(_openVideo(item));
                                    }
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.cardDark,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        _buildMediaThumbnail(item),
                                        if (item.type == MediaType.video)
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color.fromRGBO(
                                                  0,
                                                  0,
                                                  0,
                                                  0.65,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: const Icon(
                                                Icons.videocam_rounded,
                                                size: 11,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),

                    if (_mediaCategory == _CoachMediaCategory.docs)
                      documentMedia.isEmpty
                          ? const _EmptyMediaBox(
                              label: 'No shared PDFs or documents yet.',
                            )
                          : Column(
                              children: documentMedia.map((item) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    onTap: () {
                                      sounds.playTap();
                                      if (item.type == MediaType.pdf) {
                                        widget.onOpenPdf(item);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.cardDark,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: AppColors.cardSurface,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              Icons.description_outlined,
                                              size: 16,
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
                                                  item.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.textBright,
                                                  ),
                                                ),
                                                Text(
                                                  '${item.size} · ${item.timestamp}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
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
                              }).toList(),
                            ),

                    if (_mediaCategory == _CoachMediaCategory.audio)
                      audioMedia.isEmpty
                          ? const _EmptyMediaBox(
                              label: 'No shared audio or voice notes yet.',
                            )
                          : Column(
                              children: audioMedia.map((item) {
                                final isExpanded = _expandedAudioId == item.id;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardDark,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppColors.borderSubtle,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            sounds.playTap();
                                            setState(() {
                                              _expandedAudioId = isExpanded
                                                  ? null
                                                  : item.id;
                                            });
                                          },
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: AppColors.cardSurface,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                alignment: Alignment.center,
                                                child: const Icon(
                                                  Icons.mic_rounded,
                                                  size: 16,
                                                  color: AppColors.accentLight,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      item.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            AppColors.textBright,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${item.size} · ${item.timestamp}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            AppColors.textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                isExpanded
                                                    ? Icons.expand_less_rounded
                                                    : Icons.play_circle_outline_rounded,
                                                size: 18,
                                                color: AppColors.accentLight,
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isExpanded) ...[
                                          const SizedBox(height: 10),
                                          VoiceMessagePlayer(
                                            media: item,
                                            isMe: item.senderId == 'me',
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TabPillButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: active ? AppColors.accentPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? AppColors.textBright : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active ? AppColors.textBright : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaFilterButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MediaFilterButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.cardSurface : AppColors.cardDark,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? const Color.fromRGBO(193, 160, 148, 0.4)
                : AppColors.borderWarm,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: active ? AppColors.textBright : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _EmptyMediaBox extends StatelessWidget {
  final String label;

  const _EmptyMediaBox({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color.fromRGBO(193, 160, 148, 0.12),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    );
  }
}

class _BrokenThumb extends StatelessWidget {
  const _BrokenThumb();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.broken_image_outlined,
        size: 20,
        color: AppColors.textMuted,
      ),
    );
  }
}

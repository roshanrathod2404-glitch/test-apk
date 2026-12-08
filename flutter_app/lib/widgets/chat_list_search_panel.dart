import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'chat_list_widgets.dart';
import 'profile_picture_modal.dart';

enum AdminSearchFilter {
  photos,
  gifs,
  links,
  videos,
  documents,
  audio,
  polls,
  events,
}

class SearchFilterOptionMeta {
  final AdminSearchFilter filter;
  final String label;
  final IconData icon;
  final String emptySubtitle;

  const SearchFilterOptionMeta({
    required this.filter,
    required this.label,
    required this.icon,
    required this.emptySubtitle,
  });
}

const List<SearchFilterOptionMeta> kAdminSearchFilterOptions = [
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.photos,
    label: 'Photos',
    icon: Icons.photo_camera_outlined,
    emptySubtitle: 'Shared client progress and meal photos will appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.gifs,
    label: 'GIFs',
    icon: Icons.gif_box_outlined,
    emptySubtitle: 'Animated GIFs shared in client or group chats appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.links,
    label: 'Links',
    icon: Icons.explore_outlined,
    emptySubtitle: 'Shared workout or nutrition links from chats appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.videos,
    label: 'Videos',
    icon: Icons.videocam_outlined,
    emptySubtitle: 'Shared workout and form-check videos will appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.documents,
    label: 'Documents',
    icon: Icons.description_outlined,
    emptySubtitle: 'Diet plans, PDFs, and shared files will appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.audio,
    label: 'Audio',
    icon: Icons.music_note_outlined,
    emptySubtitle: 'Client and coach voice notes will appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.polls,
    label: 'Polls',
    icon: Icons.poll_outlined,
    emptySubtitle: 'Client check-in polls and wellness surveys appear here.',
  ),
  SearchFilterOptionMeta(
    filter: AdminSearchFilter.events,
    label: 'Events',
    icon: Icons.calendar_today_outlined,
    emptySubtitle: 'Scheduled wellness reminders and session events appear here.',
  ),
];

final RegExp _kUrlMatchRe = RegExp(
  r'(?:https?:\/\/|www\.)[^\s<>"\]\)]+',
  caseSensitive: false,
);

class ChatListSearchPanel extends StatelessWidget {
  final String query;
  final SearchFilterOptionMeta? activeFilterMeta;
  final List<Contact> contacts;
  final List<ChatGroup> groups;
  final List<AssignedReport> reports;
  final List<WellnessReminder> reminders;
  final List<ChatMessage> allMessages;
  final VoidCallback onDismissSearch;
  final ValueChanged<AdminSearchFilter> onSelectFilter;
  final VoidCallback onClearFilterOnly;
  final VoidCallback onClearAllSearch;
  final ValueChanged<String> onOpenChat;
  final ValueChanged<Contact> onOpenPersonInfo;
  final ValueChanged<Contact> onLongPressContact;
  final ValueChanged<ProfileAvatarPreviewData> onPreviewAvatar;
  final ValueChanged<SharedMedia>? onOpenPdf;
  final void Function(String url, String title)? onOpenImage;
  final VoidCallback? onOpenReminders;
  final VoidCallback onOpenSettings;

  const ChatListSearchPanel({
    super.key,
    required this.query,
    required this.activeFilterMeta,
    required this.contacts,
    required this.groups,
    required this.reports,
    required this.reminders,
    required this.allMessages,
    required this.onDismissSearch,
    required this.onSelectFilter,
    required this.onClearFilterOnly,
    required this.onClearAllSearch,
    required this.onOpenChat,
    required this.onOpenPersonInfo,
    required this.onLongPressContact,
    required this.onPreviewAvatar,
    this.onOpenPdf,
    this.onOpenImage,
    this.onOpenReminders,
    required this.onOpenSettings,
  });

  String _resolveChatTitle(String chatId) {
    for (final c in contacts) {
      if (c.id == chatId) {
        return c.savedName.isNotEmpty ? c.savedName : c.actualName;
      }
    }
    for (final g in groups) {
      if (g.id == chatId) return g.name;
    }
    return 'Client Chat';
  }

  Contact? _findContactForReport(AssignedReport report) {
    final targetId = report.customerUid ?? report.submittedByContactId ?? '';
    for (final c in contacts) {
      if (c.id == targetId || c.uid == targetId) return c;
    }
    return null;
  }

  ImageProvider? _resolveMediaImageProvider(String? rawUrl) {
    final safe = sanitizeMediaUrl(rawUrl, MediaUrlContext.image);
    if (safe.isEmpty) return null;
    if (safe.startsWith('data:image/')) {
      final commaIdx = safe.indexOf(',');
      if (commaIdx > 0) {
        try {
          return MemoryImage(base64Decode(safe.substring(commaIdx + 1)));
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

  bool _matchesMediaQuery(
    String chatId,
    String text,
    SharedMedia? media,
    String q,
  ) {
    if (q.isEmpty) return true;
    final chatTitle = _resolveChatTitle(chatId).toLowerCase();
    return chatTitle.contains(q) ||
        text.toLowerCase().contains(q) ||
        (media?.name ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    if (activeFilterMeta == null && query.isEmpty) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onDismissSearch,
        child: Container(
          color: AppColors.bgDeep,
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
            child: GestureDetector(
              onTap: () {},
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.bgBase,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderWarm),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.45),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < kAdminSearchFilterOptions.length; i++)
                        _buildSearchFilterOptionRow(
                          kAdminSearchFilterOptions[i],
                          showDivider: i < kAdminSearchFilterOptions.length - 1,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (activeFilterMeta != null) {
      return _buildFilteredResultsView(activeFilterMeta!);
    }

    final matchingContacts = contacts.where((c) {
      return c.savedName.toLowerCase().contains(query) ||
          c.actualName.toLowerCase().contains(query) ||
          c.phone.toLowerCase().contains(query) ||
          (c.lastMessage ?? '').toLowerCase().contains(query);
    }).toList();

    final matchingGroups = groups.where((g) {
      return g.name.toLowerCase().contains(query) ||
          g.description.toLowerCase().contains(query) ||
          (g.lastMessage ?? '').toLowerCase().contains(query);
    }).toList();

    final matchingMessages = allMessages.where((m) {
      return m.text.toLowerCase().contains(query) ||
          (m.media?.name ?? '').toLowerCase().contains(query);
    }).take(20).toList();

    final matchingReports = reports.where((r) {
      final clientName = _findContactForReport(r)?.savedName ?? '';
      return r.title.toLowerCase().contains(query) ||
          r.category.value.toLowerCase().contains(query) ||
          r.description.toLowerCase().contains(query) ||
          clientName.toLowerCase().contains(query);
    }).take(12).toList();

    final hasAny = matchingContacts.isNotEmpty ||
        matchingGroups.isNotEmpty ||
        matchingMessages.isNotEmpty ||
        matchingReports.isNotEmpty;

    return Material(
      color: AppColors.bgDeep,
      child: Column(
        children: [
          _buildQuickFilterBar(),
          Expanded(
            child: !hasAny
                ? _buildSearchEmptyResult(
                    icon: Icons.search_off_rounded,
                    title: 'No Matching Results',
                    subtitle:
                        'Try another keyword or choose a filter category above.',
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (matchingContacts.isNotEmpty) ...[
                        const _SearchSectionHeader(title: 'CHATS & CONTACTS'),
                        ...matchingContacts.map(
                          (c) => ChatListContactRow(
                            contact: c,
                            onTap: () {
                              sounds.playTap();
                              onOpenChat(c.id);
                            },
                            onLongPress: () {
                              sounds.playTap();
                              onLongPressContact(c);
                            },
                            onPreviewAvatar: onPreviewAvatar,
                          ),
                        ),
                      ],
                      if (matchingGroups.isNotEmpty) ...[
                        const _SearchSectionHeader(title: 'GROUPS'),
                        ...matchingGroups.map(
                          (g) => ChatListGroupRow(
                            group: g,
                            onTap: () {
                              sounds.playTap();
                              onOpenChat(g.id);
                            },
                          ),
                        ),
                      ],
                      if (matchingReports.isNotEmpty) ...[
                        const _SearchSectionHeader(title: 'CLIENT REPORTS'),
                        ...matchingReports.map(_buildReportSearchCard),
                      ],
                      if (matchingMessages.isNotEmpty) ...[
                        const _SearchSectionHeader(title: 'MESSAGES'),
                        ...matchingMessages.map(_buildMatchedMessageCard),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchFilterOptionRow(
    SearchFilterOptionMeta option, {
    required bool showDivider,
  }) {
    return InkWell(
      onTap: () => onSelectFilter(option.filter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(
                  bottom: BorderSide(
                    color: Color.fromRGBO(58, 45, 43, 0.55),
                  ),
                )
              : null,
        ),
        child: Row(
          children: [
            Icon(
              option.icon,
              size: 20,
              color: AppColors.accentLight,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                option.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.textDim.withAlpha(150),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.north_west_rounded,
                size: 13,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickFilterBar() {
    return Material(
      color: AppColors.bgBase,
      child: Container(
        height: 44,
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.borderWarm)),
        ),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          itemCount: kAdminSearchFilterOptions.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final opt = kAdminSearchFilterOptions[index];
            return InkWell(
              onTap: () => onSelectFilter(opt.filter),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: AppColors.bgDeep,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.borderWarm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(opt.icon, size: 13, color: AppColors.accentLight),
                    const SizedBox(width: 6),
                    Text(
                      opt.label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFilteredResultsView(SearchFilterOptionMeta meta) {
    final List<Widget> items = [];

    switch (meta.filter) {
      case AdminSearchFilter.gifs:
        for (final m in allMessages) {
          final media = m.media;
          final isGifMedia = media != null &&
              ((media.mimeType ?? '').toLowerCase().contains('gif') ||
                  media.url.toLowerCase().contains('.gif') ||
                  media.name.toLowerCase().contains('.gif') ||
                  media.url.toLowerCase().contains('giphy') ||
                  media.url.toLowerCase().contains('tenor'));
          final isGifText = m.text.toLowerCase().contains('gif');
          if (!isGifMedia && !isGifText) continue;
          if (media != null &&
              _matchesMediaQuery(m.chatId, m.text, media, query)) {
            items.add(_buildMediaMessageCard(m, meta.filter));
          } else if (query.isEmpty ||
              m.text.toLowerCase().contains(query) ||
              _resolveChatTitle(m.chatId).toLowerCase().contains(query)) {
            items.add(_buildMatchedMessageCard(m));
          }
        }
        break;

      case AdminSearchFilter.photos:
        for (final m in allMessages) {
          if (m.media?.type != MediaType.image) continue;
          if (_matchesMediaQuery(m.chatId, m.text, m.media, query)) {
            items.add(_buildMediaMessageCard(m, meta.filter));
          }
        }
        for (final r in reports) {
          final rm = r.submittedMedia;
          if (rm == null || rm.type != MediaType.image) continue;
          final contact = _findContactForReport(r);
          final clientName = contact?.savedName ?? r.submittedByName ?? '';
          if (query.isEmpty ||
              r.title.toLowerCase().contains(query) ||
              clientName.toLowerCase().contains(query) ||
              rm.name.toLowerCase().contains(query)) {
            items.add(_buildReportMediaCard(r, rm, contact));
          }
        }
        break;

      case AdminSearchFilter.videos:
        for (final m in allMessages) {
          if (m.media?.type != MediaType.video) continue;
          if (_matchesMediaQuery(m.chatId, m.text, m.media, query)) {
            items.add(_buildMediaMessageCard(m, meta.filter));
          }
        }
        for (final r in reports) {
          final rm = r.submittedMedia;
          if (rm == null || rm.type != MediaType.video) continue;
          final contact = _findContactForReport(r);
          final clientName = contact?.savedName ?? r.submittedByName ?? '';
          if (query.isEmpty ||
              r.title.toLowerCase().contains(query) ||
              clientName.toLowerCase().contains(query) ||
              rm.name.toLowerCase().contains(query)) {
            items.add(_buildReportMediaCard(r, rm, contact));
          }
        }
        break;

      case AdminSearchFilter.documents:
        for (final m in allMessages) {
          final mt = m.media?.type;
          if (mt != MediaType.pdf &&
              mt != MediaType.document &&
              mt != MediaType.file) {
            continue;
          }
          if (_matchesMediaQuery(m.chatId, m.text, m.media, query)) {
            items.add(_buildMediaMessageCard(m, meta.filter));
          }
        }
        for (final r in reports) {
          final rm = r.submittedMedia;
          if (rm == null) continue;
          if (rm.type != MediaType.pdf &&
              rm.type != MediaType.document &&
              rm.type != MediaType.file) {
            continue;
          }
          final contact = _findContactForReport(r);
          final clientName = contact?.savedName ?? r.submittedByName ?? '';
          if (query.isEmpty ||
              r.title.toLowerCase().contains(query) ||
              clientName.toLowerCase().contains(query) ||
              rm.name.toLowerCase().contains(query)) {
            items.add(_buildReportMediaCard(r, rm, contact));
          }
        }
        break;

      case AdminSearchFilter.audio:
        for (final m in allMessages) {
          if (m.media?.type != MediaType.audio) continue;
          if (_matchesMediaQuery(m.chatId, m.text, m.media, query)) {
            items.add(_buildMediaMessageCard(m, meta.filter));
          }
        }
        break;

      case AdminSearchFilter.links:
        for (final m in allMessages) {
          final match = _kUrlMatchRe.firstMatch(m.text);
          if (match == null) continue;
          final chatName = _resolveChatTitle(m.chatId).toLowerCase();
          if (query.isEmpty ||
              m.text.toLowerCase().contains(query) ||
              chatName.contains(query)) {
            items.add(_buildLinkMessageCard(m, match.group(0)!));
          }
        }
        break;

      case AdminSearchFilter.polls:
        for (final m in allMessages) {
          final lower = m.text.toLowerCase();
          if (!lower.contains('poll') &&
              !lower.contains('vote') &&
              !lower.contains('check-in')) {
            continue;
          }
          if (query.isEmpty ||
              lower.contains(query) ||
              _resolveChatTitle(m.chatId).toLowerCase().contains(query)) {
            items.add(_buildMatchedMessageCard(m));
          }
        }
        for (final r in reports) {
          final clientName =
              (_findContactForReport(r)?.savedName ?? r.submittedByName ?? '')
                  .toLowerCase();
          if (query.isEmpty ||
              r.title.toLowerCase().contains(query) ||
              r.category.value.toLowerCase().contains(query) ||
              r.status.value.toLowerCase().contains(query) ||
              r.description.toLowerCase().contains(query) ||
              clientName.contains(query)) {
            items.add(_buildReportSearchCard(r));
          }
        }
        break;

      case AdminSearchFilter.events:
        for (final rem in reminders) {
          if (query.isEmpty ||
              rem.title.toLowerCase().contains(query) ||
              rem.category.value.toLowerCase().contains(query) ||
              (rem.notes ?? '').toLowerCase().contains(query) ||
              rem.time.toLowerCase().contains(query)) {
            items.add(_buildReminderSearchCard(rem));
          }
        }
        break;
    }

    return Material(
      color: AppColors.bgDeep,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.bgBase,
              border: Border(bottom: BorderSide(color: AppColors.borderWarm)),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.accentPrimary),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        meta.icon,
                        size: 14,
                        color: AppColors.accentLight,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        meta.label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onClearFilterOnly,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppColors.accentLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${items.length} ${items.length == 1 ? 'result' : 'results'}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onClearAllSearch,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'All filters',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentLight,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? _buildSearchEmptyResult(
                    icon: meta.icon,
                    title: 'No ${meta.label} Found',
                    subtitle: query.isNotEmpty
                        ? 'No ${meta.label.toLowerCase()} match "$query".'
                        : meta.emptySubtitle,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: items.length,
                    itemBuilder: (_, index) => items[index],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaMessageCard(
    ChatMessage message,
    AdminSearchFilter filter,
  ) {
    final media = message.media;
    if (media == null) return const SizedBox.shrink();
    final chatName = _resolveChatTitle(message.chatId);
    final senderLabel =
        message.senderId == 'me' ? 'You · $chatName' : chatName;
    final imageProvider =
        (filter == AdminSearchFilter.photos || filter == AdminSearchFilter.gifs)
            ? _resolveMediaImageProvider(media.url)
            : null;

    final IconData fallbackIcon = switch (filter) {
      AdminSearchFilter.photos => Icons.photo_camera_outlined,
      AdminSearchFilter.gifs => Icons.gif_box_outlined,
      AdminSearchFilter.videos => Icons.videocam_outlined,
      AdminSearchFilter.documents => Icons.description_outlined,
      AdminSearchFilter.audio => Icons.graphic_eq_rounded,
      _ => Icons.attach_file_rounded,
    };

    final durationLabel = media.durationSec != null
        ? '${(media.durationSec! ~/ 60)}:${(media.durationSec! % 60).toString().padLeft(2, '0')}'
        : null;

    final subtitleParts = <String>[
      senderLabel,
      if (media.size.isNotEmpty) media.size,
      if (durationLabel != null) durationLabel,
    ];

    return InkWell(
      onTap: () {
        sounds.playTap();
        if ((filter == AdminSearchFilter.photos ||
                filter == AdminSearchFilter.gifs) &&
            onOpenImage != null &&
            media.url.isNotEmpty) {
          onOpenImage!(media.url, media.name);
          return;
        }
        if (filter == AdminSearchFilter.documents &&
            media.type == MediaType.pdf &&
            onOpenPdf != null &&
            media.url.isNotEmpty) {
          onOpenPdf!(media);
          return;
        }
        onDismissSearch();
        onOpenChat(message.chatId);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
                image: imageProvider != null
                    ? DecorationImage(image: imageProvider, fit: BoxFit.cover)
                    : null,
              ),
              alignment: Alignment.center,
              child: imageProvider == null
                  ? Icon(fallbackIcon, size: 20, color: AppColors.accentLight)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text.isNotEmpty ? message.text : media.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  message.timestamp,
                  style: const TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                IconButton(
                  tooltip: 'Open chat',
                  onPressed: () {
                    sounds.playTap();
                    onDismissSearch();
                    onOpenChat(message.chatId);
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 14,
                    color: AppColors.accentLight,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportMediaCard(
    AssignedReport report,
    SharedMedia media,
    Contact? contact,
  ) {
    final clientName =
        contact?.savedName ?? report.submittedByName ?? 'Client Report';
    final imageProvider = media.type == MediaType.image
        ? _resolveMediaImageProvider(media.url)
        : null;

    return InkWell(
      onTap: () {
        sounds.playTap();
        if (media.type == MediaType.image &&
            onOpenImage != null &&
            media.url.isNotEmpty) {
          onOpenImage!(media.url, report.title);
          return;
        }
        if (media.type == MediaType.pdf &&
            onOpenPdf != null &&
            media.url.isNotEmpty) {
          onOpenPdf!(media);
          return;
        }
        if (contact != null) {
          onDismissSearch();
          onOpenPersonInfo(contact);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
                image: imageProvider != null
                    ? DecorationImage(image: imageProvider, fit: BoxFit.cover)
                    : null,
              ),
              alignment: Alignment.center,
              child: imageProvider == null
                  ? const Icon(
                      Icons.assignment_outlined,
                      size: 20,
                      color: AppColors.accentLight,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${report.title} · ${media.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$clientName · Report Attachment',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              report.submittedAt ?? report.deadlineTime,
              style: const TextStyle(
                fontSize: 10,
                fontFamily: 'monospace',
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkMessageCard(ChatMessage message, String rawUrl) {
    final chatName = _resolveChatTitle(message.chatId);
    final normalizedUrl =
        rawUrl.toLowerCase().startsWith('http') ? rawUrl : 'https://$rawUrl';
    final safeHttps =
        normalizedUrl.toLowerCase().startsWith('https://') ? normalizedUrl : '';

    return InkWell(
      onTap: () {
        sounds.playTap();
        onDismissSearch();
        onOpenChat(message.chatId);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.explore_outlined,
                size: 20,
                color: AppColors.accentLight,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rawUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentLight,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$chatName · ${message.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (safeHttps.isNotEmpty)
              IconButton(
                tooltip: 'Open link',
                onPressed: () {
                  final uri = Uri.tryParse(safeHttps);
                  if (uri != null) {
                    unawaited(
                      launchUrl(uri, mode: LaunchMode.externalApplication),
                    );
                  }
                },
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: AppColors.accentLight,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportSearchCard(AssignedReport report) {
    final contact = _findContactForReport(report);
    final clientName =
        contact?.savedName ?? report.submittedByName ?? 'Client';
    final statusLabel = switch (report.status) {
      ReportStatus.submitted => 'Submitted',
      ReportStatus.reviewed => 'Reviewed',
      ReportStatus.pending => 'Pending',
    };
    final statusColor = switch (report.status) {
      ReportStatus.submitted => AppColors.accentLight,
      ReportStatus.reviewed => AppColors.success,
      ReportStatus.pending => AppColors.textMuted,
    };

    return InkWell(
      onTap: () {
        sounds.playTap();
        onDismissSearch();
        if (contact != null) {
          onOpenPersonInfo(contact);
        } else if (report.customerUid != null &&
            report.customerUid!.isNotEmpty) {
          onOpenChat(report.customerUid!);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
              ),
              alignment: Alignment.center,
              child: Text(
                report.category.value.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentLight,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$clientName · Due ${report.deadlineTime}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.borderWarm),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderSearchCard(WellnessReminder reminder) {
    final daysSummary = reminder.repeatDays.isNotEmpty
        ? reminder.repeatDays.join(', ')
        : 'Daily';

    return InkWell(
      onTap: () {
        sounds.playTap();
        onDismissSearch();
        if (onOpenReminders != null) {
          onOpenReminders!();
        } else {
          onOpenSettings();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: AppColors.accentLight,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${reminder.time} ${reminder.period.value} · $daysSummary',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.borderWarm),
              ),
              child: Text(
                reminder.isEnabled ? 'Active' : 'Paused',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: reminder.isEnabled
                      ? AppColors.success
                      : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchedMessageCard(ChatMessage message) {
    final chatName = _resolveChatTitle(message.chatId);
    return InkWell(
      onTap: () {
        sounds.playTap();
        onDismissSearch();
        onOpenChat(message.chatId);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color.fromRGBO(42, 32, 30, 0.7)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderWarm),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 16,
                color: AppColors.accentLight,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chatName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message.text.isNotEmpty
                        ? message.text
                        : (message.media?.name ?? 'Attachment'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              message.timestamp,
              style: const TextStyle(
                fontSize: 10,
                fontFamily: 'monospace',
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchEmptyResult({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderWarm),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 22, color: AppColors.accentLight),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSectionHeader extends StatelessWidget {
  final String title;

  const _SearchSectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      color: AppColors.bgDeep,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: AppColors.accentLight,
        ),
      ),
    );
  }
}

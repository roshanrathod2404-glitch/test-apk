import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'profile_picture_modal.dart';
import 'typing_indicator.dart';

String getGroupInitials(String name) {
  if (name.trim().isEmpty) return 'GP';
  final words =
      name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'GP';
  if (words.length == 1) {
    final w = words.first;
    return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
  }
  return '${words[0][0]}${words[1][0]}'.toUpperCase();
}

Widget buildChatAvatarWidget(
  String rawAvatar,
  String fallbackText, {
  double size = 48,
}) {
  final safeAvatar = sanitizeMediaUrl(rawAvatar, MediaUrlContext.avatar);
  final initialsSource = fallbackText.trim();
  final initials = initialsSource.length >= 2
      ? initialsSource.substring(0, 2).toUpperCase()
      : (initialsSource.isNotEmpty ? initialsSource.toUpperCase() : '?');

  if (safeAvatar.startsWith('data:image/')) {
    final commaIdx = safeAvatar.indexOf(',');
    if (commaIdx > 0) {
      try {
        return Image.memory(
          base64Decode(safeAvatar.substring(commaIdx + 1)),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Text(initials),
        );
      } catch (_) {}
    }
  } else if (safeAvatar.startsWith('https://')) {
    return Image.network(
      safeAvatar,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Text(initials),
    );
  }

  return Text(
    initials,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.textBright,
    ),
  );
}

class ChatListContactRow extends StatelessWidget {
  final Contact contact;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<ProfileAvatarPreviewData> onPreviewAvatar;

  const ChatListContactRow({
    super.key,
    required this.contact,
    required this.onTap,
    required this.onLongPress,
    required this.onPreviewAvatar,
  });

  @override
  Widget build(BuildContext context) {
    final isPinned = contact.isPinned == true;
    final hasUnread = contact.unreadCount > 0;
    final isTyping = backendService.isContactTyping(contact.id);

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isPinned
              ? const Color.fromRGBO(46, 35, 33, 0.5)
              : (hasUnread
                  ? const Color.fromRGBO(42, 32, 31, 0.3)
                  : Colors.transparent),
          border: Border(
            bottom: const BorderSide(
              color: Color.fromRGBO(42, 32, 30, 0.7),
            ),
            left: isPinned
                ? const BorderSide(color: AppColors.accentPrimary, width: 2)
                : BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () {
                sounds.playTap();
                onPreviewAvatar(
                  ProfileAvatarPreviewData(
                    avatarUrl: contact.avatar,
                    name: contact.savedName,
                    subtitle: contact.phone.isNotEmpty
                        ? contact.phone
                        : contact.actualName,
                  ),
                );
              },
              child: Stack(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.cardElevDark,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderHighlight),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: buildChatAvatarWidget(
                      contact.avatar,
                      contact.actualName.isNotEmpty
                          ? contact.actualName
                          : contact.savedName,
                    ),
                  ),
                  if (contact.isOnline)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4EAA78),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.bgHeader,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        contact.savedName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              hasUnread ? FontWeight.w700 : FontWeight.w600,
                          color: AppColors.textBright,
                        ),
                      ),
                      if (isPinned)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF42312E),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color.fromRGBO(90, 66, 62, 0.6),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.push_pin_rounded,
                                size: 10,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Pinned',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFD8C4BC),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (contact.isCustomer == true)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF42312E),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color.fromRGBO(90, 66, 62, 0.6),
                            ),
                          ),
                          child: const Text(
                            'Customer',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFD8C4BC),
                            ),
                          ),
                        ),
                      if (contact.disappearingConfig?.enabled == true)
                        const Icon(
                          Icons.timer_outlined,
                          size: 12,
                          color: AppColors.accentLight,
                        ),
                      if (hasUnread)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.accentPrimary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (isTyping)
                    const Row(
                      children: [
                        TypingDots(
                          color: AppColors.accentLight,
                          dotSize: 4,
                          spacing: 2.5,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'typing...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w500,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      (contact.lastMessage ?? '').isNotEmpty
                          ? contact.lastMessage!
                          : contact.phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            hasUnread ? FontWeight.w500 : FontWeight.w400,
                        color: hasUnread
                            ? AppColors.textBright
                            : AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isPinned) ...[
                      const Icon(
                        Icons.push_pin_rounded,
                        size: 12,
                        color: AppColors.accentLight,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      contact.lastMessageTime ?? '',
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (hasUnread) ...[
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${contact.unreadCount}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: AppColors.textBright,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ChatListGroupRow extends StatelessWidget {
  final ChatGroup group;
  final VoidCallback onTap;

  const ChatListGroupRow({
    super.key,
    required this.group,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnread = group.unreadCount > 0;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: Color.fromRGBO(42, 32, 30, 0.7),
            ),
          ),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF4D3632),
                        Color(0xFF3B2926),
                        Color(0xFF281C1B),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF523B36)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    getGroupInitials(group.name),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppColors.textBright,
                    ),
                  ),
                ),
                Positioned(
                  bottom: -3,
                  right: -3,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A201F),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderWarm),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.groups_rounded,
                      size: 10,
                      color: AppColors.accentLight,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                hasUnread ? FontWeight.w700 : FontWeight.w600,
                            color: AppColors.textBright,
                          ),
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 6),
                          decoration: const BoxDecoration(
                            color: AppColors.accentPrimary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        'Group • ${group.memberIds.length} members',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const Text(
                        ' • ',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.borderWarm,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          (group.lastMessage ?? '').isNotEmpty
                              ? group.lastMessage!
                              : group.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                hasUnread ? FontWeight.w500 : FontWeight.w400,
                            color: hasUnread
                                ? AppColors.textBright
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  group.lastMessageTime ?? '',
                  style: const TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    color: AppColors.textSecondary,
                  ),
                ),
                if (hasUnread) ...[
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${group.unreadCount}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: AppColors.textBright,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ChatListEmptyState extends StatelessWidget {
  final String query;
  final bool isGroups;
  final bool isUnread;
  final bool isCustomers;
  final VoidCallback onClearUnread;
  final VoidCallback onOpenMakeGroup;
  final VoidCallback onOpenAddContact;

  const ChatListEmptyState({
    super.key,
    required this.query,
    required this.isGroups,
    required this.isUnread,
    required this.isCustomers,
    required this.onClearUnread,
    required this.onOpenMakeGroup,
    required this.onOpenAddContact,
  });

  @override
  Widget build(BuildContext context) {
    final title = isUnread
        ? 'No Unread Messages'
        : isGroups
            ? (query.isNotEmpty ? 'No Matching Groups' : 'No Groups Yet')
            : isCustomers
                ? 'No Customers Yet'
                : (query.isNotEmpty
                    ? 'No Matching Chats'
                    : 'No Conversations Yet');

    final body = isUnread
        ? 'All client and group conversations are caught up right now.'
        : isGroups
            ? 'Create a group from the menu to organize coaching announcements or member circles.'
            : isCustomers
                ? 'Signed-in customers automatically appear here, or you can add and tag a contact manually.'
                : (query.isNotEmpty
                    ? 'Try searching a different name or phone number.'
                    : 'When customers sign in or you add a contact, conversations will sync here live.');

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  height: 1.5,
                ),
              ),
              if (isUnread) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: onClearUnread,
                  icon: const Icon(Icons.forum_outlined, size: 16),
                  label: const Text(
                    'Show All Chats',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ] else if (isGroups && query.isEmpty) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: onOpenMakeGroup,
                  icon: const Icon(Icons.groups_outlined, size: 16),
                  label: const Text(
                    'Create Group',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ] else if (isCustomers || (!isGroups && query.isEmpty)) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: onOpenAddContact,
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                  label: Text(
                    isCustomers ? 'Add New Customer' : 'Add New Contact',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ChatListContactContextMenu extends StatelessWidget {
  final Contact contact;
  final VoidCallback onClose;
  final VoidCallback onTogglePin;
  final VoidCallback onOpenPersonInfo;
  final VoidCallback onOpenChat;

  const ChatListContactContextMenu({
    super.key,
    required this.contact,
    required this.onClose,
    required this.onTogglePin,
    required this.onOpenPersonInfo,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final isWide = screen.width >= 600;
    final isPinned = contact.isPinned == true;

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: onClose,
          child: Container(color: const Color.fromRGBO(0, 0, 0, 0.6)),
        ),
        Align(
          alignment: isWide ? Alignment.center : Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.55),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(bottom: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Color.fromRGBO(96, 67, 61, 0.6),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.bgBase,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: AppColors.cardElevated),
                              ),
                              clipBehavior: Clip.antiAlias,
                              alignment: Alignment.center,
                              child: buildChatAvatarWidget(
                                contact.avatar,
                                contact.actualName.isNotEmpty
                                    ? contact.actualName
                                    : contact.savedName,
                                size: 44,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          contact.savedName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (isPinned) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color.fromRGBO(
                                              145,
                                              107,
                                              96,
                                              0.5,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                              color: const Color.fromRGBO(
                                                193,
                                                160,
                                                148,
                                                0.4,
                                              ),
                                            ),
                                          ),
                                          child: const Text(
                                            'Pinned',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    contact.phone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: onClose,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: AppColors.accentLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ChatListContextMenuOption(
                        icon: isPinned
                            ? Icons.push_pin_outlined
                            : Icons.push_pin_rounded,
                        iconBg: AppColors.cardElevated,
                        title: isPinned ? 'Unpin Contact' : 'Pin Contact',
                        subtitle: isPinned
                            ? 'Remove pin from top of chat list'
                            : 'Always keep contact pinned at the very top of chats',
                        onTap: onTogglePin,
                      ),
                      const SizedBox(height: 6),
                      ChatListContextMenuOption(
                        icon: Icons.person_outline_rounded,
                        iconBg: AppColors.cardSurface,
                        title: 'View Person Info',
                        subtitle: 'Saved name, actual name, shared media',
                        onTap: onOpenPersonInfo,
                      ),
                      const SizedBox(height: 6),
                      ChatListContextMenuOption(
                        icon: Icons.chat_bubble_outline_rounded,
                        iconBg: AppColors.cardSurface,
                        title: 'Open Conversation',
                        subtitle: 'Send messages, files & voice notes',
                        onTap: onOpenChat,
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

class ChatListAdminMenuRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const ChatListAdminMenuRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.accentLight),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ChatListFilterChipButton extends StatelessWidget {
  final String label;
  final int countBadge;
  final bool highlightBadge;
  final bool active;
  final VoidCallback onTap;

  const ChatListFilterChipButton({
    super.key,
    required this.label,
    this.countBadge = 0,
    this.highlightBadge = false,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 12),
        decoration: BoxDecoration(
          color: active ? AppColors.cardSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: active
              ? Border.all(
                  color: const Color.fromRGBO(255, 255, 255, 0.1),
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? AppColors.textBright : AppColors.textSecondary,
              ),
            ),
            if (countBadge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: highlightBadge
                      ? AppColors.accentPrimary
                      : (active ? AppColors.bgBase : const Color(0xFF2A201F)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$countBadge',
                  style: TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    fontWeight:
                        highlightBadge ? FontWeight.w700 : FontWeight.w500,
                    color: (active || highlightBadge)
                        ? AppColors.textBright
                        : AppColors.accentLight,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ChatListContextMenuOption extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const ChatListContextMenuOption({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardElevated),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: AppColors.accentLight),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

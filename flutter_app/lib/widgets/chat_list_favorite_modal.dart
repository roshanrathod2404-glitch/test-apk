import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'chat_list_widgets.dart';

class FavoriteUsersModal extends StatefulWidget {
  final List<Contact> contacts;
  final bool Function(String contactId) onTogglePin;
  final VoidCallback onClose;
  final VoidCallback onOpenAddContact;

  const FavoriteUsersModal({
    super.key,
    required this.contacts,
    required this.onTogglePin,
    required this.onClose,
    required this.onOpenAddContact,
  });

  @override
  State<FavoriteUsersModal> createState() => _FavoriteUsersModalState();
}

class _FavoriteUsersModalState extends State<FavoriteUsersModal> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final favQuery = _searchController.text.trim().toLowerCase();
    final sortedContacts = [...widget.contacts]
      ..sort((a, b) {
        final aPinned = a.isPinned == true ? 1 : 0;
        final bPinned = b.isPinned == true ? 1 : 0;
        if (aPinned != bPinned) return bPinned.compareTo(aPinned);
        return a.savedName.toLowerCase().compareTo(b.savedName.toLowerCase());
      });

    final visibleContacts = sortedContacts.where((c) {
      if (favQuery.isEmpty) return true;
      return c.savedName.toLowerCase().contains(favQuery) ||
          c.actualName.toLowerCase().contains(favQuery) ||
          c.phone.toLowerCase().contains(favQuery);
    }).toList();

    final pinnedCount = widget.contacts.where((c) => c.isPinned == true).length;

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () {
              sounds.playTap();
              widget.onClose();
            },
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.78)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 420,
                    maxHeight: MediaQuery.of(context).size.height * 0.84,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cardElevated),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.58),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.cardSurface,
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardElevated),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppColors.cardElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.star_rounded,
                                  size: 18,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Favorite Users',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '$pinnedCount pinned at top of chats',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  sounds.playTap();
                                  widget.onClose();
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.accentLight,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.cardSurface,
                              hintText: 'Search contacts to star or pin...',
                              hintStyle: const TextStyle(
                                fontSize: 12,
                                color: Color.fromRGBO(184, 163, 155, 0.7),
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color.fromRGBO(96, 67, 61, 0.5),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color.fromRGBO(96, 67, 61, 0.5),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.accentPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Flexible(
                          child: visibleContacts.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'No matching contacts found.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                )
                              : Material(
                                  color: Colors.transparent,
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      12,
                                    ),
                                    itemCount: visibleContacts.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 6),
                                    itemBuilder: (context, idx) {
                                      final contact = visibleContacts[idx];
                                      final isPinned = contact.isPinned == true;
                                      return InkWell(
                                        onTap: () {
                                          sounds.playChime();
                                          widget.onTogglePin(contact.id);
                                        },
                                        borderRadius: BorderRadius.circular(14),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isPinned
                                                ? AppColors.cardSurface
                                                : AppColors.bgDeep,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: isPinned
                                                  ? AppColors.accentPrimary
                                                  : AppColors.borderWarm,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: const BoxDecoration(
                                                  color: AppColors.cardElevated,
                                                  shape: BoxShape.circle,
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                alignment: Alignment.center,
                                                child: buildChatAvatarWidget(
                                                  contact.avatar,
                                                  contact.actualName.isNotEmpty
                                                      ? contact.actualName
                                                      : contact.savedName,
                                                  size: 36,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      contact.savedName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                    Text(
                                                      contact.phone.isNotEmpty
                                                          ? contact.phone
                                                          : contact.email,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color: AppColors
                                                            .accentLight,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                isPinned
                                                    ? Icons.star_rounded
                                                    : Icons.star_outline_rounded,
                                                size: 20,
                                                color: isPinned
                                                    ? AppColors.accentLight
                                                    : AppColors.textMuted,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                          decoration: const BoxDecoration(
                            color: Color(0xFF2A201F),
                            border: Border(
                              top: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    sounds.playTap();
                                    widget.onOpenAddContact();
                                  },
                                  icon: const Icon(
                                    Icons.person_add_alt_1_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'New Contact',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.cardSurface,
                                    foregroundColor: AppColors.accentLight,
                                    side: const BorderSide(
                                      color: AppColors.cardElevated,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    sounds.playTap();
                                    widget.onClose();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentPrimary,
                                    foregroundColor: AppColors.textPrimary,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Done',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

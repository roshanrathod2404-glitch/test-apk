import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'disappearing_messages_modal.dart';

/// Per-contact disappearing messages overview matching src/components/DisappearingMessagesOverviewScreen.tsx.
class DisappearingMessagesOverviewScreen extends StatefulWidget {
  final VoidCallback onBack;
  final ValueChanged<String>? onOpenChat;

  const DisappearingMessagesOverviewScreen({
    super.key,
    required this.onBack,
    this.onOpenChat,
  });

  @override
  State<DisappearingMessagesOverviewScreen> createState() =>
      _DisappearingMessagesOverviewScreenState();
}

class _DisappearingMessagesOverviewScreenState
    extends State<DisappearingMessagesOverviewScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  late List<Contact> _contacts;
  String _searchQuery = '';
  Contact? _editingContact;
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _contacts = backendService.getContacts();
    _unsubscribe = backendService.subscribe(_refreshContacts);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refreshContacts() {
    if (!mounted) return;
    setState(() {
      _contacts = backendService.getContacts();
    });
  }

  String _formatTimerBadge(Contact contact) {
    final config = contact.disappearingConfig;
    if (config == null || !config.enabled) return 'Off';
    final sec = config.durationSeconds;
    if (sec == 86400) return 'Active (24h)';
    if (sec == 604800) return 'Active (7d)';
    if (sec == 7776000) return 'Active (90d)';
    return 'Active (${config.label})';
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

  String _initialsFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'SF';
    return trimmed.length >= 2 ? trimmed.substring(0, 2) : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.toLowerCase().trim();
    final filteredContacts = _contacts.where((c) {
      if (q.isEmpty) return true;
      return c.savedName.toLowerCase().contains(q) ||
          c.actualName.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q);
    }).toList();

    final enabledContacts = filteredContacts
        .where((c) => c.disappearingConfig?.enabled == true)
        .toList();
    final disabledContacts = filteredContacts
        .where((c) => c.disappearingConfig?.enabled != true)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Sticky Header
              Container(
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(33, 27, 26, 0.95),
                  border: Border(
                    bottom: BorderSide(color: AppColors.cardSurface),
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
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: AppColors.textPrimary,
                          ),
                          tooltip: 'Back',
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Disappearing Messages Overview',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.3,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '${enabledContacts.length} active · ${disabledContacts.length} off',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                ),
              ),

              // Main Scrollable Content
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Informational Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(56, 42, 40, 0.80),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color.fromRGBO(96, 67, 61, 0.60),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            margin: const EdgeInsets.only(top: 2),
                            decoration: BoxDecoration(
                              color: AppColors.cardElevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.verified_user_outlined,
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
                                  'Per-Chat Privacy & Auto-Deletion',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Select any contact below to set or update auto-expiration for new messages. Messages will automatically disappear from both sides once the timeframe expires.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.45,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Search Bar
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.cardSurface,
                        hintText: 'Search contact by name or phone...',
                        hintStyle: const TextStyle(
                          fontSize: 12,
                          color: AppColors.accentPrimary,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: AppColors.accentLight,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.cardElevated),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.cardElevated),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppColors.accentPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 1: Enabled (ON)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 14,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'ENABLED (ON)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(145, 107, 96, 0.40),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color.fromRGBO(145, 107, 96, 0.50),
                              ),
                            ),
                            child: Text(
                              '${enabledContacts.length} active',
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (enabledContacts.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A201F),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardSurface),
                        ),
                        child: const Text(
                          'No contacts currently have disappearing messages enabled. Tap any contact below to turn it on.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.accentLight,
                          ),
                        ),
                      )
                    else
                      Column(
                        children: enabledContacts.map((contact) {
                          final timerBadge = _formatTimerBadge(contact);
                          final avatarProvider =
                              _resolveAvatarProvider(contact.avatar);
                          final subtitle =
                              (contact.lastMessage != null &&
                                      contact.lastMessage!.isNotEmpty)
                                  ? contact.lastMessage!
                                  : contact.phone;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () {
                                sounds.playTap();
                                setState(() => _editingContact = contact);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      145,
                                      107,
                                      96,
                                      0.60,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppColors.cardElevated,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.accentPrimary,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          alignment: Alignment.center,
                                          child: avatarProvider != null
                                              ? Image(
                                                  image: avatarProvider,
                                                  width: 40,
                                                  height: 40,
                                                  fit: BoxFit.cover,
                                                )
                                              : Text(
                                                  _initialsFor(
                                                    contact.savedName,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                        ),
                                        Positioned(
                                          bottom: -2,
                                          right: -2,
                                          child: Container(
                                            width: 14,
                                            height: 14,
                                            decoration: BoxDecoration(
                                              color: AppColors.accentPrimary,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: AppColors.bgBase,
                                                width: 2,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              Icons.access_time_rounded,
                                              size: 8,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            contact.savedName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color.fromRGBO(
                                          145,
                                          107,
                                          96,
                                          0.80,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.accentPrimary,
                                        ),
                                      ),
                                      child: Text(
                                        timerBadge,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: AppColors.accentLight,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                    const SizedBox(height: 16),

                    // SECTION 2: Disabled (OFF)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.cancel_outlined,
                                size: 14,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'DISABLED (OFF)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.bgBase,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.cardSurface),
                            ),
                            child: Text(
                              '${disabledContacts.length} contacts',
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                                color: AppColors.accentLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (disabledContacts.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A201F),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardSurface),
                        ),
                        child: const Text(
                          'All contacts have disappearing messages enabled.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.accentLight,
                          ),
                        ),
                      )
                    else
                      Column(
                        children: disabledContacts.map((contact) {
                          final avatarProvider =
                              _resolveAvatarProvider(contact.avatar);
                          final subtitle =
                              (contact.lastMessage != null &&
                                      contact.lastMessage!.isNotEmpty)
                                  ? contact.lastMessage!
                                  : contact.phone;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () {
                                sounds.playTap();
                                setState(() => _editingContact = contact);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2A201F),
                                  borderRadius: BorderRadius.circular(16),
                                  border:
                                      Border.all(color: AppColors.cardSurface),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: AppColors.cardSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.cardElevated,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      alignment: Alignment.center,
                                      child: avatarProvider != null
                                          ? Image(
                                              image: avatarProvider,
                                              width: 40,
                                              height: 40,
                                              fit: BoxFit.cover,
                                            )
                                          : Text(
                                              _initialsFor(contact.savedName),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.accentLight,
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            contact.savedName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFFA68F86),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.bgBase,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.cardSurface,
                                        ),
                                      ),
                                      child: const Text(
                                        'Off',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.accentLight,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 16,
                                      color: AppColors.accentLight,
                                    ),
                                  ],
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

          if (_editingContact != null)
            DisappearingMessagesModal(
              contact: _editingContact!,
              onClose: () => setState(() => _editingContact = null),
              onUpdated: _refreshContacts,
            ),
        ],
      ),
    );
  }
}

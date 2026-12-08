import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

/// Blocked contacts management directory matching src/components/BlockPeopleScreen.tsx.
class BlockPeopleScreen extends StatefulWidget {
  final VoidCallback onBack;

  const BlockPeopleScreen({
    super.key,
    required this.onBack,
  });

  @override
  State<BlockPeopleScreen> createState() => _BlockPeopleScreenState();
}

class _BlockPeopleScreenState extends State<BlockPeopleScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Contact> _blockedContacts = [];
  String _searchQuery = '';
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _reload();
    _unsubscribe = backendService.subscribe(_reload);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _blockedContacts =
          backendService.getContacts().where((c) => c.isBlocked).toList();
    });
  }

  void _handleUnblock(String id) {
    sounds.playTap();
    backendService.unblockContact(id);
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
    final queryLower = _searchQuery.toLowerCase();
    final filtered = _blockedContacts.where((c) {
      if (queryLower.isEmpty) return true;
      return c.savedName.toLowerCase().contains(queryLower) ||
          c.actualName.toLowerCase().contains(queryLower) ||
          c.phone.contains(_searchQuery);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Column(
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
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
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
                          const Text(
                            'Blocked Contacts',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${_blockedContacts.length} blocked',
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

          // Scrollable Body
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Info Banner
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color.fromRGBO(96, 67, 61, 0.60),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(69, 10, 10, 0.60),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.gpp_maybe_outlined,
                            size: 20,
                            color: Color(0xFFFCA5A5),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Blocked Users Directory',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Blocked people cannot send you messages, share wellness media, or see when you are active. You can unblock them anytime.',
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.45,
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

                // Search Bar (only shown when there are blocked contacts)
                if (_blockedContacts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.cardSurface,
                        hintText: 'Search blocked people...',
                        hintStyle: const TextStyle(
                          fontSize: 12,
                          color: Color.fromRGBO(184, 163, 155, 0.50),
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color.fromRGBO(96, 67, 61, 0.50),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color.fromRGBO(96, 67, 61, 0.50),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: AppColors.accentPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),

                // Blocked List
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: filtered.isEmpty
                      ? Container(
                          margin: const EdgeInsets.symmetric(vertical: 16),
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(56, 42, 40, 0.40),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.cardElevated),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 32,
                                color: AppColors.accentPrimary,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'No blocked contacts',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Contacts you block will appear in this list for quick management.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          children: filtered.map((contact) {
                            final avatarProvider =
                                _resolveAvatarProvider(contact.avatar);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      96,
                                      67,
                                      61,
                                      0.60,
                                    ),
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color.fromRGBO(0, 0, 0, 0.22),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: AppColors.cardElevated,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: const Color.fromRGBO(
                                                  153,
                                                  27,
                                                  27,
                                                  0.40,
                                                ),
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
                                                      contact.actualName,
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          AppColors.textPrimary,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  contact.actualName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.accentLight,
                                                  ),
                                                ),
                                                if (contact.phone.isNotEmpty)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                      top: 2,
                                                    ),
                                                    child: Text(
                                                      contact.phone,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontFamily: 'monospace',
                                                        color:
                                                            AppColors.textMuted,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    ElevatedButton(
                                      onPressed: () =>
                                          _handleUnblock(contact.id),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.cardElevated,
                                        foregroundColor: AppColors.textPrimary,
                                        minimumSize: const Size(0, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        elevation: 1,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      child: const Text(
                                        'Unblock',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

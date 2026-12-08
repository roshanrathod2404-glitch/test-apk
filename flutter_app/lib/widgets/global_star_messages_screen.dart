import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

/// Cross-chat starred messages archive matching src/components/GlobalStarMessagesScreen.tsx.
class GlobalStarMessagesScreen extends StatefulWidget {
  final VoidCallback onBack;
  final ValueChanged<String> onOpenChat;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const GlobalStarMessagesScreen({
    super.key,
    required this.onBack,
    required this.onOpenChat,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<GlobalStarMessagesScreen> createState() =>
      _GlobalStarMessagesScreenState();
}

class _GlobalStarMessagesScreenState extends State<GlobalStarMessagesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<ChatMessage> _starredMessages = [];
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
      _starredMessages = backendService.getAllStarredMessages();
    });
  }

  void _handleUnstar(String id) {
    sounds.playStar();
    backendService.toggleStarMessage(id);
  }

  ImageProvider? _resolveImageProvider(
    String? rawUrl,
    MediaUrlContext contextType,
  ) {
    final safe = sanitizeMediaUrl(rawUrl, contextType);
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

  String _twoCharInitials(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return 'WC';
    return trimmed.length >= 2 ? trimmed.substring(0, 2) : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final queryLower = _searchQuery.toLowerCase();
    final filtered = _starredMessages.where((m) {
      if (queryLower.isEmpty) return true;
      return m.text.toLowerCase().contains(queryLower) ||
          (m.senderName ?? '').toLowerCase().contains(queryLower) ||
          (m.media?.name ?? '').toLowerCase().contains(queryLower);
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
                            'Global Starred Messages',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${_starredMessages.length} starred across all chats',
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
                // Search Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                      hintText: 'Search saved wellness tips and messages...',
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
                        borderSide:
                            const BorderSide(color: AppColors.accentPrimary),
                      ),
                    ),
                  ),
                ),

                // Starred Messages List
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
                                Icons.star_rounded,
                                size: 32,
                                color: AppColors.accentPrimary,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'No starred messages found',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tap the star on any wellness protocol or chat message to keep it accessible here.',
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
                          children: filtered.map((msg) {
                            final contact =
                                backendService.getContactById(msg.chatId);
                            final group =
                                backendService.getGroupById(msg.chatId);
                            final title = contact != null
                                ? contact.savedName
                                : (group != null
                                    ? group.name
                                    : 'Wellness Chat');
                            final avatarProvider = _resolveImageProvider(
                              contact?.avatar,
                              MediaUrlContext.avatar,
                            );
                            final media = msg.media;
                            final safeImageUrl =
                                media?.type == MediaType.image
                                    ? sanitizeMediaUrl(
                                        media!.url,
                                        MediaUrlContext.image,
                                      )
                                    : '';
                            final imageProvider =
                                media?.type == MediaType.image &&
                                        safeImageUrl.isNotEmpty
                                    ? _resolveImageProvider(
                                        safeImageUrl,
                                        MediaUrlContext.image,
                                      )
                                    : null;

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
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Message Header
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 32,
                                                height: 32,
                                                decoration: BoxDecoration(
                                                  color: AppColors.cardElevated,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: const Color.fromRGBO(
                                                      145,
                                                      107,
                                                      96,
                                                      0.40,
                                                    ),
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                alignment: Alignment.center,
                                                child: avatarProvider != null
                                                    ? Image(
                                                        image: avatarProvider,
                                                        width: 32,
                                                        height: 32,
                                                        fit: BoxFit.cover,
                                                      )
                                                    : Text(
                                                        _twoCharInitials(title),
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppColors
                                                              .textPrimary,
                                                        ),
                                                      ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                    Text(
                                                      msg.timestamp,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        color: AppColors
                                                            .accentLight,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _handleUnstar(msg.id),
                                          constraints: const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          ),
                                          padding: const EdgeInsets.all(6),
                                          icon: const Icon(
                                            Icons.star_rounded,
                                            size: 18,
                                            color: AppColors.accentLight,
                                          ),
                                          tooltip: 'Unstar',
                                        ),
                                      ],
                                    ),

                                    // Media Image Preview
                                    if (media?.type == MediaType.image &&
                                        imageProvider != null) ...[
                                      const SizedBox(height: 10),
                                      GestureDetector(
                                        onTap: () => widget.onOpenImage(
                                          safeImageUrl,
                                          media!.name,
                                        ),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: AspectRatio(
                                            aspectRatio: 16 / 9,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Container(
                                                  color: const Color.fromRGBO(
                                                    0,
                                                    0,
                                                    0,
                                                    0.20,
                                                  ),
                                                ),
                                                Image(
                                                  image: imageProvider,
                                                  fit: BoxFit.cover,
                                                ),
                                                Container(
                                                  decoration:
                                                      const BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topCenter,
                                                      end: Alignment
                                                          .bottomCenter,
                                                      colors: [
                                                        Colors.transparent,
                                                        Color.fromRGBO(
                                                          0,
                                                          0,
                                                          0,
                                                          0.70,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  alignment:
                                                      Alignment.bottomLeft,
                                                  padding:
                                                      const EdgeInsets.all(10),
                                                  child: Text(
                                                    media!.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],

                                    // Media PDF Preview
                                    if (media?.type == MediaType.pdf) ...[
                                      const SizedBox(height: 10),
                                      InkWell(
                                        onTap: () => widget.onOpenPdf(media!),
                                        borderRadius: BorderRadius.circular(16),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: AppColors.bgBase,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: AppColors.cardElevated,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 32,
                                                height: 32,
                                                decoration: BoxDecoration(
                                                  color:
                                                      AppColors.accentPrimary,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                alignment: Alignment.center,
                                                child: const Icon(
                                                  Icons.description_outlined,
                                                  size: 16,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      media!.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${media.size} · Tap to inspect PDF',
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
                                              const Icon(
                                                Icons.open_in_new_rounded,
                                                size: 16,
                                                color: AppColors.accentLight,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],

                                    // Text Content
                                    if (msg.text.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color.fromRGBO(
                                            33,
                                            27,
                                            26,
                                            0.40,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color.fromRGBO(
                                              96,
                                              67,
                                              61,
                                              0.20,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          msg.text,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            height: 1.45,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],

                                    // Jump to Conversation CTA
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: InkWell(
                                        onTap: () {
                                          sounds.playTap();
                                          widget.onOpenChat(msg.chatId);
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 4,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons
                                                    .chat_bubble_outline_rounded,
                                                size: 14,
                                                color: AppColors.accentLight,
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                'Jump to conversation',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.accentLight,
                                                ),
                                              ),
                                            ],
                                          ),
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

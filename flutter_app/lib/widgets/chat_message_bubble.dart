import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'chat_attachment_helpers.dart';
import 'voice_message_player.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isGroupChat;
  final ValueChanged<ChatMessage> onLongPressMessage;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isGroupChat,
    required this.onLongPressMessage,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  Widget build(BuildContext context) {
    final msg = message;
    final isMe = msg.senderId == 'me';
    final isSystem = msg.senderId == 'system';

    if (isSystem) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(56, 42, 40, 0.80),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color.fromRGBO(96, 67, 61, 0.30),
            ),
          ),
          child: Text(
            msg.text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.accentLight),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment:
            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!isMe && isGroupChat)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 2),
              child: Text(
                msg.senderName ?? 'Member',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentLight,
                ),
              ),
            ),
          GestureDetector(
            onLongPress: () {
              sounds.playTap();
              onLongPressMessage(msg);
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.80,
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isMe ? const Color(0xFF553C37) : AppColors.cardDark,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMe ? 16 : 3),
                    bottomRight: Radius.circular(isMe ? 3 : 16),
                  ),
                  border: Border.all(
                    color: const Color.fromRGBO(255, 255, 255, 0.10),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (msg.isDeletedForEveryone == true)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 14,
                              color: Color.fromRGBO(193, 160, 148, 0.70),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'This message was deleted',
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: Color.fromRGBO(193, 160, 148, 0.80),
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (msg.replyTo != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(0, 0, 0, 0.20),
                            borderRadius: BorderRadius.circular(8),
                            border: const Border(
                              left: BorderSide(
                                color: AppColors.accentLight,
                                width: 2,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                msg.replyTo!.senderName,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              Text(
                                msg.replyTo!.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color.fromRGBO(232, 216, 206, 0.80),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (msg.media != null)
                        ChatMediaAttachmentCard(
                          media: msg.media!,
                          isMe: isMe,
                          onOpenPdf: onOpenPdf,
                          onOpenImage: onOpenImage,
                        ),
                      if (msg.text.isNotEmpty)
                        SelectableText(
                          msg.text,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: AppColors.textPrimary,
                          ),
                        ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.isPinned == true) ...[
                          const Icon(
                            Icons.push_pin_rounded,
                            size: 11,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                        ],
                        if (msg.isDisappearing == true) ...[
                          const Icon(
                            Icons.timer_outlined,
                            size: 11,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                        ],
                        if (msg.isStarred) ...[
                          const Icon(
                            Icons.star_rounded,
                            size: 12,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          msg.timestamp,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFA3A3A3),
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            msg.status == MessageStatus.sent
                                ? Icons.check_rounded
                                : Icons.done_all_rounded,
                            size: 14,
                            color: msg.status == MessageStatus.read
                                ? AppColors.accentLight
                                : const Color(0xFFA3A3A3),
                          ),
                        ],
                      ],
                    ),
                    if (msg.reactions != null && msg.reactions!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.only(top: 4),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Color.fromRGBO(255, 255, 255, 0.10),
                            ),
                          ),
                        ),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: msg.reactions!.entries.map((entry) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(0, 0, 0, 0.30),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    entry.key,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${entry.value}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontFamily: 'monospace',
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatMediaAttachmentCard extends StatelessWidget {
  final SharedMedia media;
  final bool isMe;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const ChatMediaAttachmentCard({
    super.key,
    required this.media,
    required this.isMe,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  Widget build(BuildContext context) {
    if (media.type == MediaType.image) {
      final provider =
          resolveChatImageProvider(media.url, MediaUrlContext.image);
      if (provider != null) {
        return GestureDetector(
          onTap: () => onOpenImage(media.url, media.name),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color.fromRGBO(0, 0, 0, 0.20),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image(image: provider, fit: BoxFit.cover),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color.fromRGBO(0, 0, 0, 0.75),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              media.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (media.size.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              media.size,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.accentLight,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color.fromRGBO(0, 0, 0, 0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color.fromRGBO(145, 107, 96, 0.40),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.image_outlined,
              size: 16,
              color: AppColors.accentLight,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                media.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (media.type == MediaType.video) {
      final safeVid = sanitizeMediaUrl(media.url, MediaUrlContext.video);
      return GestureDetector(
        onTap: () {
          if (safeVid.startsWith('https://')) {
            final uri = Uri.tryParse(safeVid);
            if (uri != null) {
              unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
            }
          }
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(0, 0, 0, 0.40),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color.fromRGBO(145, 107, 96, 0.30),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 112,
                color: Colors.black,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Color.fromRGBO(145, 107, 96, 0.90),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 24,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      safeVid.startsWith('https://')
                          ? 'Tap to play video'
                          : 'Video attachment (${media.name})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                color: const Color.fromRGBO(0, 0, 0, 0.30),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.movie_outlined,
                            size: 14,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              media.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      media.size,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.accentLight,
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

    if (media.type == MediaType.pdf) {
      final safePdf = sanitizeMediaUrl(media.url, MediaUrlContext.pdf);
      return GestureDetector(
        onTap: () => onOpenPdf(media),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(0, 0, 0, 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color.fromRGBO(145, 107, 96, 0.40),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(69, 10, 10, 0.70),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color.fromRGBO(153, 27, 27, 0.60),
                  ),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  size: 18,
                  color: Color(0xFFFECACA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      media.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${media.size} · Tap to read PDF',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ],
                ),
              ),
              if (safePdf.startsWith('https://'))
                IconButton(
                  onPressed: () {
                    final uri = Uri.tryParse(safePdf);
                    if (uri != null) {
                      unawaited(
                        launchUrl(uri, mode: LaunchMode.externalApplication),
                      );
                    }
                  },
                  icon: const Icon(
                    Icons.download_rounded,
                    size: 16,
                    color: AppColors.accentLight,
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
      );
    }

    if (media.type == MediaType.audio) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: VoiceMessagePlayer(media: media, isMe: isMe),
      );
    }

    // Document or Generic File
    final isDoc = media.type == MediaType.document;
    final safeFileUrl = sanitizeMediaUrl(
      media.url,
      isDoc ? MediaUrlContext.document : MediaUrlContext.file,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(0, 0, 0, 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color.fromRGBO(145, 107, 96, 0.40),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDoc ? AppColors.cardElevated : AppColors.cardSurface,
              borderRadius: BorderRadius.circular(8),
              border: isDoc
                  ? null
                  : Border.all(
                      color: const Color.fromRGBO(96, 67, 61, 0.60),
                    ),
            ),
            child: Icon(
              isDoc ? Icons.description_outlined : Icons.folder_outlined,
              size: 18,
              color: AppColors.accentLight,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  media.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${media.size} · ${isDoc ? 'Document' : 'File'}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.accentLight,
                  ),
                ),
              ],
            ),
          ),
          if (safeFileUrl.startsWith('https://'))
            IconButton(
              onPressed: () {
                final uri = Uri.tryParse(safeFileUrl);
                if (uri != null) {
                  unawaited(
                    launchUrl(uri, mode: LaunchMode.externalApplication),
                  );
                }
              },
              icon: const Icon(
                Icons.download_rounded,
                size: 16,
                color: AppColors.accentLight,
              ),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }
}

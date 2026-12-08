import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

class ChatMessageOptionsModal extends StatelessWidget {
  final ChatMessage targetMessage;
  final VoidCallback onClose;
  final ValueChanged<String> onReaction;
  final VoidCallback onReply;
  final VoidCallback onRequestDelete;
  final VoidCallback onToggleStar;
  final VoidCallback onTogglePin;

  const ChatMessageOptionsModal({
    super.key,
    required this.targetMessage,
    required this.onClose,
    required this.onReaction,
    required this.onReply,
    required this.onRequestDelete,
    required this.onToggleStar,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final previewText = targetMessage.text.isNotEmpty
        ? targetMessage.text
        : (targetMessage.media != null
            ? targetMessage.media!.name
            : 'Shared Attachment');

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onClose,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.60)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Container(
                        padding: const EdgeInsets.only(bottom: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Color.fromRGBO(96, 67, 61, 0.60),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'MESSAGE OPTIONS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    previewText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color.fromRGBO(232, 216, 206, 0.80),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              onTap: onClose,
                              borderRadius: BorderRadius.circular(999),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Quick Reactions & Reply Row
                      Row(
                        children: [
                          for (final emoji in const ['❤️', '🌿', '💧']) ...[
                            InkWell(
                              onTap: () => onReaction(emoji),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.bgBase,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.cardElevated,
                                  ),
                                ),
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              sounds.playTap();
                              onReply();
                            },
                            icon: const Icon(
                              Icons.reply_rounded,
                              size: 14,
                              color: AppColors.accentLight,
                            ),
                            label: const Text(
                              'Reply',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // 1. Delete
                      InkWell(
                        onTap: () {
                          sounds.playTap();
                          onRequestDelete();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(69, 10, 10, 0.30),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color:
                                      const Color.fromRGBO(127, 29, 29, 0.30),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      153,
                                      27,
                                      27,
                                      0.50,
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFFCA5A5),
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Delete',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFFECACA),
                                      ),
                                    ),
                                    Text(
                                      'Delete for Everyone or Delete for Me',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color:
                                            Color.fromRGBO(252, 165, 165, 0.70),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // 2. Star
                      InkWell(
                        onTap: onToggleStar,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(96, 67, 61, 0.30),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.cardElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      145,
                                      107,
                                      96,
                                      0.50,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  targetMessage.isStarred
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 18,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      targetMessage.isStarred
                                          ? 'Unstar'
                                          : 'Star',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      targetMessage.isStarred
                                          ? 'Remove from Starred Messages'
                                          : 'Save to Starred Messages',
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
                      ),
                      const SizedBox(height: 6),

                      // 3. Pin Message
                      InkWell(
                        onTap: () {
                          sounds.playTap();
                          onTogglePin();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(96, 67, 61, 0.30),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.cardElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      145,
                                      107,
                                      96,
                                      0.50,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  targetMessage.isPinned == true
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: 18,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      targetMessage.isPinned == true
                                          ? 'Unpin Message'
                                          : 'Pin Message',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      targetMessage.isPinned == true
                                          ? 'Unpin from conversation top'
                                          : 'Pin message to top of conversation',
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
                      ),
                    ],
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

class ChatDeleteChoiceModal extends StatelessWidget {
  final ChatMessage targetMessage;
  final AppUserRole currentRole;
  final VoidCallback onDismiss;
  final VoidCallback onDeleteForEveryone;
  final VoidCallback onDeleteForMe;

  const ChatDeleteChoiceModal({
    super.key,
    required this.targetMessage,
    required this.currentRole,
    required this.onDismiss,
    required this.onDeleteForEveryone,
    required this.onDeleteForMe,
  });

  @override
  Widget build(BuildContext context) {
    final canDeleteForEveryone =
        currentRole == AppUserRole.admin || targetMessage.senderId == 'me';

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onDismiss,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.70)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(69, 10, 10, 0.70),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color.fromRGBO(153, 27, 27, 0.60),
                              ),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: Color(0xFFFCA5A5),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Delete Message?',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Choose how you want to delete this message',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (canDeleteForEveryone) ...[
                        ElevatedButton.icon(
                          onPressed: onDeleteForEveryone,
                          icon: const Icon(Icons.delete_outline_rounded, size: 14),
                          label: const Text(
                            'Delete for Everyone',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                const Color.fromRGBO(127, 29, 29, 0.60),
                            foregroundColor: const Color(0xFFFEE2E2),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: Color.fromRGBO(185, 28, 28, 0.50),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      ElevatedButton.icon(
                        onPressed: onDeleteForMe,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 14,
                          color: AppColors.accentLight,
                        ),
                        label: const Text(
                          'Delete for Me',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color.fromRGBO(96, 67, 61, 0.70),
                          foregroundColor: AppColors.textPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                              color: Color.fromRGBO(145, 107, 96, 0.40),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: onDismiss,
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                    ],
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

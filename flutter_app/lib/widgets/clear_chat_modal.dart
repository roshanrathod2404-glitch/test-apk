import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

enum _ClearMode { exceptStarred, all }

/// Confirmation dialog for clearing a chat conversation with a toggle
/// preserving or deleting starred messages, matching src/components/ClearChatModal.tsx.
class ClearChatModal extends StatefulWidget {
  final bool isOpen;
  final VoidCallback onClose;
  final ValueChanged<bool> onConfirmClear;
  final String contactName;
  final int totalMessagesCount;
  final int starredMessagesCount;

  const ClearChatModal({
    super.key,
    required this.isOpen,
    required this.onClose,
    required this.onConfirmClear,
    required this.contactName,
    required this.totalMessagesCount,
    required this.starredMessagesCount,
  });

  @override
  State<ClearChatModal> createState() => _ClearChatModalState();
}

class _ClearChatModalState extends State<ClearChatModal> {
  _ClearMode _clearMode = _ClearMode.exceptStarred;

  void _handleExecute() {
    sounds.playTap();
    widget.onConfirmClear(_clearMode == _ClearMode.exceptStarred);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOpen) return const SizedBox.shrink();

    final isExceptStarred = _clearMode == _ClearMode.exceptStarred;

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.65),
                        blurRadius: 32,
                        offset: Offset(0, 16),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: AppColors.cardSurface,
                          border: Border(
                            bottom: BorderSide(color: AppColors.cardElevated),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: const Color.fromRGBO(
                                        69,
                                        10,
                                        10,
                                        0.70,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          153,
                                          27,
                                          27,
                                          0.60,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: Color(0xFFFCA5A5),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Clear Chat',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          widget.contactName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                            InkWell(
                              onTap: () {
                                sounds.playTap();
                                widget.onClose();
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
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

                      // Body
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Choose how you would like to clear this conversation:',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: AppColors.textPrimary.withAlpha(230),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Option 1: Clear Except Starred
                            InkWell(
                              onTap: () {
                                sounds.playTap();
                                setState(
                                  () => _clearMode = _ClearMode.exceptStarred,
                                );
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isExceptStarred
                                      ? AppColors.cardSurface
                                      : const Color(0xFF2A201F),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isExceptStarred
                                        ? AppColors.accentPrimary
                                        : const Color.fromRGBO(96, 67, 61, 0.40),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 16,
                                      height: 16,
                                      margin: const EdgeInsets.only(top: 2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isExceptStarred
                                            ? AppColors.accentPrimary
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: isExceptStarred
                                              ? AppColors.accentLight
                                              : AppColors.cardElevated,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: isExceptStarred
                                          ? Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.star_rounded,
                                                size: 14,
                                                color: AppColors.accentLight,
                                              ),
                                              const SizedBox(width: 6),
                                              const Text(
                                                'Clear Except Starred',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const Spacer(),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.bgBase,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'Recommended',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color:
                                                        AppColors.accentLight,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          RichText(
                                            text: TextSpan(
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textMuted,
                                                height: 1.4,
                                              ),
                                              children: [
                                                const TextSpan(
                                                  text:
                                                      'Deletes all messages in this chat, but keeps your ',
                                                ),
                                                TextSpan(
                                                  text:
                                                      '${widget.starredMessagesCount}',
                                                  style: const TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text:
                                                      ' starred message${widget.starredMessagesCount == 1 ? '' : 's'} safely intact.',
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Option 2: Clear All Messages
                            InkWell(
                              onTap: () {
                                sounds.playTap();
                                setState(() => _clearMode = _ClearMode.all);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: !isExceptStarred
                                      ? AppColors.cardSurface
                                      : const Color(0xFF2A201F),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: !isExceptStarred
                                        ? const Color.fromRGBO(153, 27, 27, 0.80)
                                        : const Color.fromRGBO(96, 67, 61, 0.40),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 16,
                                      height: 16,
                                      margin: const EdgeInsets.only(top: 2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: !isExceptStarred
                                            ? const Color(0xFFB91C1C)
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: !isExceptStarred
                                              ? const Color(0xFFF87171)
                                              : AppColors.cardElevated,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: !isExceptStarred
                                          ? Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline_rounded,
                                                size: 14,
                                                color: Color(0xFFF87171),
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                'Clear All Messages',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFFFECACA),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Permanently deletes the entire conversation history (${widget.totalMessagesCount} message${widget.totalMessagesCount == 1 ? '' : 's'}), including starred items.',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Warning banner
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(69, 26, 3, 0.30),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color.fromRGBO(120, 53, 15, 0.40),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 14,
                                    color: Color(0xFFFBBF24),
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'This action cannot be undone once confirmed.',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Color.fromRGBO(
                                          253,
                                          230,
                                          138,
                                          0.90,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Action buttons
                            Container(
                              padding: const EdgeInsets.only(top: 10),
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: AppColors.cardSurface),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () {
                                        sounds.playTap();
                                        widget.onClose();
                                      },
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF2A201F),
                                        foregroundColor: AppColors.accentLight,
                                        side: const BorderSide(
                                          color: Color.fromRGBO(
                                            96,
                                            67,
                                            61,
                                            0.40,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      child: const Text(
                                        'Cancel',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: _handleExecute,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isExceptStarred
                                            ? AppColors.accentPrimary
                                            : const Color(0xFF991B1B),
                                        foregroundColor: Colors.white,
                                        elevation: 2,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        isExceptStarred
                                            ? 'Clear Except Starred'
                                            : 'Clear All',
                                        style: const TextStyle(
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

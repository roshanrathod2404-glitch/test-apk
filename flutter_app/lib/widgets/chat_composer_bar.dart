import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'typing_indicator.dart';

class ChatHeaderBar extends StatelessWidget {
  final Contact? contact;
  final ChatGroup? group;
  final String titleName;
  final String subtitle;
  final bool isRemoteTyping;
  final VoidCallback onBack;
  final ValueChanged<Contact> onOpenPersonInfo;
  final ValueChanged<String> onMenuAction;

  const ChatHeaderBar({
    super.key,
    required this.contact,
    required this.group,
    required this.titleName,
    required this.subtitle,
    required this.isRemoteTyping,
    required this.onBack,
    required this.onOpenPersonInfo,
    required this.onMenuAction,
  });

  Widget _buildHeaderAvatar() {
    final safeAvatar = sanitizeMediaUrl(contact?.avatar, MediaUrlContext.avatar);
    Widget inner;
    if (safeAvatar.startsWith('data:image/')) {
      final commaIdx = safeAvatar.indexOf(',');
      if (commaIdx > 0) {
        try {
          inner = Image.memory(
            base64Decode(safeAvatar.substring(commaIdx + 1)),
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _initialsAvatar(),
          );
        } catch (_) {
          inner = _initialsAvatar();
        }
      } else {
        inner = _initialsAvatar();
      }
    } else if (safeAvatar.startsWith('https://')) {
      inner = Image.network(
        safeAvatar,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _initialsAvatar(),
      );
    } else {
      inner = _initialsAvatar();
    }

    return Stack(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF2D2321),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF3D2E2B)),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: inner,
        ),
        if (contact?.isOnline == true && contact?.isBlocked == false)
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: const Color(0xFF4EAA78),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF1E1716),
                  width: 2,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _initialsAvatar() {
    final letters = titleName.length >= 2
        ? titleName.substring(0, 2)
        : (titleName.isNotEmpty ? titleName : 'C');
    return Text(
      letters,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textBright,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentContact = contact;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: const BoxDecoration(
        color: Color.fromRGBO(30, 23, 22, 0.85),
        border: Border(
          bottom: BorderSide(
            color: Color.fromRGBO(255, 255, 255, 0.10),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  sounds.playTap();
                  onBack();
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
                child: InkWell(
                  onTap: currentContact != null
                      ? () {
                          sounds.playTap();
                          onOpenPersonInfo(currentContact);
                        }
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        _buildHeaderAvatar(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      titleName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textBright,
                                      ),
                                    ),
                                  ),
                                  if (currentContact?.isCustomer == true) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF42312E),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: const Color.fromRGBO(
                                            90,
                                            66,
                                            62,
                                            0.60,
                                          ),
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
                                  ],
                                  if (currentContact
                                          ?.disappearingConfig?.enabled ==
                                      true) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.timer_outlined,
                                      size: 14,
                                      color: AppColors.accentLight,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 1),
                              if (isRemoteTyping)
                                Row(
                                  children: [
                                    const TypingDots(
                                      color: AppColors.accentLight,
                                      dotSize: 4,
                                      spacing: 2.5,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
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
                                  currentContact?.disappearingConfig?.enabled ==
                                          true
                                      ? '$subtitle · ${currentContact!.disappearingConfig!.label}'
                                      : subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFFA89086),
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
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: Color(0xFFD8C4BC),
                ),
                tooltip: 'Chat options',
                color: AppColors.cardDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(
                    color: AppColors.borderWarm,
                  ),
                ),
                onOpened: () => sounds.playTap(),
                onSelected: onMenuAction,
                itemBuilder: (_) => [
                  if (currentContact != null)
                    const PopupMenuItem<String>(
                      value: 'details',
                      child: Text(
                        'View Contact Details',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  if (currentContact != null)
                    PopupMenuItem<String>(
                      value: 'disappearing',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 14,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Disappearing Messages',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  currentContact.disappearingConfig?.enabled ==
                                          true
                                      ? AppColors.accentPrimary
                                      : AppColors.bgBase,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              currentContact.disappearingConfig?.enabled == true
                                  ? 'ON'
                                  : 'OFF',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: currentContact
                                            .disappearingConfig?.enabled ==
                                        true
                                    ? Colors.white
                                    : AppColors.accentLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (currentContact != null)
                    PopupMenuItem<String>(
                      value: 'customer',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 14,
                                color: AppColors.accentLight,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Customer Status',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: currentContact.isCustomer == true
                                  ? AppColors.accentPrimary
                                  : AppColors.bgBase,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              currentContact.isCustomer == true ? 'YES' : 'NO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: currentContact.isCustomer == true
                                    ? Colors.white
                                    : AppColors.accentLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const PopupMenuItem<String>(
                    value: 'wallpaper',
                    child: Row(
                      children: [
                        Icon(
                          Icons.palette_outlined,
                          size: 14,
                          color: AppColors.accentLight,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Chat Wallpaper & Theme',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'clear',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 14,
                          color: AppColors.accentLight,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Clear Chat',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'export',
                    child: Text(
                      'Export Chat History',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (currentContact != null)
                    PopupMenuItem<String>(
                      value: 'block',
                      child: Text(
                        currentContact.isBlocked
                            ? 'Unblock Contact'
                            : 'Block Contact',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFFCA5A5),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatComposerBar extends StatelessWidget {
  final TextEditingController inputController;
  final bool isRecording;
  final int recordSeconds;
  final bool showAttachMenu;
  final VoidCallback onToggleAttachMenu;
  final ValueChanged<String> onInputChanged;
  final VoidCallback onSend;
  final VoidCallback onStartRecording;
  final VoidCallback onCancelRecording;
  final VoidCallback onSendVoiceNote;

  const ChatComposerBar({
    super.key,
    required this.inputController,
    required this.isRecording,
    required this.recordSeconds,
    required this.showAttachMenu,
    required this.onToggleAttachMenu,
    required this.onInputChanged,
    required this.onSend,
    required this.onStartRecording,
    required this.onCancelRecording,
    required this.onSendVoiceNote,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: const BoxDecoration(
        color: Color.fromRGBO(30, 23, 22, 0.85),
        border: Border(
          top: BorderSide(color: Color.fromRGBO(255, 255, 255, 0.10)),
        ),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.45),
            blurRadius: 24,
            offset: Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: isRecording
            ? Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderWarm),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: onCancelRecording,
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: const Color.fromRGBO(69, 10, 10, 0.60),
                        foregroundColor: const Color(0xFFFCA5A5),
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '0:${recordSeconds < 10 ? '0$recordSeconds' : recordSeconds}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: AppColors.textBright,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: onSendVoiceNote,
                      icon: const Icon(Icons.send_rounded, size: 14),
                      label: const Text(
                        'Send Voice',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: AppColors.textBright,
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Row(
                children: [
                  InkWell(
                    onTap: () {
                      sounds.playTap();
                      onToggleAttachMenu();
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: showAttachMenu
                            ? AppColors.accentPrimary
                            : const Color(0xFF2A201F),
                        border: showAttachMenu
                            ? null
                            : Border.all(color: AppColors.borderWarm),
                      ),
                      child: Icon(
                        Icons.attach_file_rounded,
                        size: 20,
                        color: showAttachMenu
                            ? Colors.white
                            : const Color(0xFFD8C4BC),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: inputController,
                      maxLength: 4000,
                      onChanged: onInputChanged,
                      onSubmitted: (_) => onSend(),
                      textInputAction: TextInputAction.send,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textBright,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: const Color(0xFF281F1E),
                        hintText: 'Type a message...',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: Color.fromRGBO(168, 144, 134, 0.70),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: AppColors.borderWarm),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: AppColors.borderWarm),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: AppColors.accentPrimary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  inputController.text.trim().isNotEmpty
                      ? InkWell(
                          onTap: onSend,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.accentPrimary,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.send_rounded,
                              size: 16,
                              color: AppColors.textBright,
                            ),
                          ),
                        )
                      : InkWell(
                          onTap: onStartRecording,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A201F),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.mic_none_rounded,
                              size: 20,
                              color: Color(0xFFD8C4BC),
                            ),
                          ),
                        ),
                ],
              ),
      ),
    );
  }
}

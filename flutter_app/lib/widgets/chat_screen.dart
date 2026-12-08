import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import '../utils/wallpaper_styles.dart';
import 'chat_attachment_helpers.dart';
import 'chat_composer_bar.dart';
import 'chat_message_bubble.dart';
import 'chat_message_modals.dart';
import 'chat_wallpaper_modal.dart';
import 'clear_chat_modal.dart';
import 'disappearing_messages_modal.dart';
import 'skeleton_loaders.dart';
import 'typing_indicator.dart';

/// Admin 1-on-1 & Group Conversation screen matching src/components/ChatScreen.tsx.
class ChatScreen extends StatefulWidget {
  final String chatId;
  final VoidCallback onBack;
  final ValueChanged<Contact> onOpenPersonInfo;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.onBack,
    required this.onOpenPersonInfo,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();

  late List<ChatMessage> _messages;
  Contact? _contact;
  ChatGroup? _group;
  late ChatWallpaperConfig _wallpaper;
  bool _isInitialLoading = true;

  bool _showAttachMenu = false;
  ChatMessage? _replyingTo;
  bool _showDisappearingModal = false;
  bool _showWallpaperModal = false;
  bool _showClearChatModal = false;

  ChatMessage? _selectedMessageForMenu;
  ChatMessage? _messageToDelete;
  EmptyStateAlert? _emptyStateAlert;
  String? _toastMessage;

  // Voice recording state
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordingTimer;
  Timer? _initialTimer;
  Timer? _toastTimer;
  VoidCallback? _unsubscribe;
  int _prevMessageCount = 0;
  bool _prevRemoteTyping = false;

  @override
  void initState() {
    super.initState();
    _initChatSession();
    _unsubscribe = backendService.subscribe(() {
      backendService.markChatAsRead(widget.chatId);
      _reloadMessages();
    });
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chatId != widget.chatId) {
      backendService.setTypingState(oldWidget.chatId, false);
      _inputController.clear();
      _initialTimer?.cancel();
      _replyingTo = null;
      _selectedMessageForMenu = null;
      _messageToDelete = null;
      _showAttachMenu = false;
      _initChatSession();
    }
  }

  void _initChatSession() {
    _isInitialLoading = true;
    backendService.setActiveChat(widget.chatId);
    backendService.markChatAsRead(widget.chatId);
    _messages = backendService.getMessagesForChat(widget.chatId);
    _prevMessageCount = _messages.length;
    _prevRemoteTyping = backendService.isContactTyping(widget.chatId);
    _contact = backendService.getContactById(widget.chatId);
    _group = backendService.getGroupById(widget.chatId);
    _wallpaper = backendService.getChatWallpaper();

    _initialTimer?.cancel();
    _initialTimer = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() => _isInitialLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    });
  }

  @override
  void dispose() {
    _initialTimer?.cancel();
    _toastTimer?.cancel();
    _recordingTimer?.cancel();
    backendService.setTypingState(widget.chatId, false);
    backendService.setActiveChat(null);
    _unsubscribe?.call();
    unawaited(_audioRecorder.dispose());
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _reloadMessages() {
    if (!mounted) return;
    final nextMessages = backendService.getMessagesForChat(widget.chatId);
    final countChanged = nextMessages.length != _prevMessageCount;
    _prevMessageCount = nextMessages.length;

    final nextRemoteTyping = backendService.isContactTyping(widget.chatId);
    final typingAppeared = nextRemoteTyping && !_prevRemoteTyping;
    _prevRemoteTyping = nextRemoteTyping;

    setState(() {
      _messages = nextMessages;
      _contact = backendService.getContactById(widget.chatId);
      _group = backendService.getGroupById(widget.chatId);
      _wallpaper = backendService.getChatWallpaper();
    });

    if (countChanged || typingAppeared) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = text);
    _toastTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Voice Note Recording (package:record)
  // ---------------------------------------------------------------------------

  Future<void> _handleStartRecording() async {
    sounds.playTap();
    backendService.setTypingState(widget.chatId, false);
    try {
      final permitted = await _audioRecorder.hasPermission();
      if (!permitted) {
        _showToast('Microphone permission denied or unavailable.');
        return;
      }
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/smartfit_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 22050,
        ),
        path: outPath,
      );
      _recordingTimer?.cancel();
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _recordSeconds += 1);
        }
      });
    } catch (_) {
      _showToast('Microphone recording is unavailable on this device.');
    }
  }

  Future<void> _handleCancelRecording() async {
    sounds.playTap();
    _recordingTimer?.cancel();
    try {
      final path = await _audioRecorder.stop();
      if (path != null) {
        final f = File(path);
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordSeconds = 0;
      });
    }
  }

  Future<void> _handleSendVoiceNote() async {
    _recordingTimer?.cancel();
    final duration = _recordSeconds < 1 ? 1 : _recordSeconds;
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });

    try {
      final path = await _audioRecorder.stop();
      if (path == null) return;
      final file = File(path);
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      final dataUrl = 'data:audio/m4a;base64,${base64Encode(bytes)}';
      final voiceMedia = SharedMedia(
        id: 'voice_${DateTime.now().millisecondsSinceEpoch}',
        chatId: widget.chatId,
        senderId: 'me',
        type: MediaType.audio,
        url: dataUrl,
        name: 'Voice Note (${duration}s)',
        size: '${(bytes.length / 1024).round().clamp(1, 99999)} KB',
        timestamp: 'Just now',
        durationSec: duration,
      );
      sounds.playSend();
      backendService.sendMessage(widget.chatId, '', media: voiceMedia);
      _reloadMessages();
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Failed to send voice note');
    }
  }

  // ---------------------------------------------------------------------------
  // Text Send & Reactions & Star
  // ---------------------------------------------------------------------------

  void _handleSend() {
    final trimmed = _inputController.text.trim();
    if (trimmed.isEmpty) return;

    try {
      if (_contact?.isBlocked == true) {
        backendService.unblockContact(_contact!.id);
      }
      sounds.playSend();
      final replyTarget = _replyingTo;
      backendService.sendMessage(
        widget.chatId,
        trimmed,
        replyTo: replyTarget != null
            ? MessageReplyTo(
                id: replyTarget.id,
                text: replyTarget.text,
                senderName: replyTarget.senderName ??
                    (replyTarget.senderId == 'me'
                        ? 'You'
                        : (_contact?.savedName ?? 'Member')),
              )
            : null,
      );
      _inputController.clear();
      setState(() => _replyingTo = null);
      _reloadMessages();
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Failed to send');
    }
  }

  void _handleToggleStar(String msgId) {
    sounds.playStar();
    final isStarred = backendService.toggleStarMessage(msgId);
    _reloadMessages();
    _showToast(isStarred ? 'Message starred' : 'Message unstarred');
  }

  void _handleReaction(String msgId, String emoji) {
    try {
      sounds.playTap();
      backendService.addReaction(msgId, emoji);
      _reloadMessages();
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to add reaction');
    }
  }

  // ---------------------------------------------------------------------------
  // Attachments & Security Verification
  // ---------------------------------------------------------------------------

  void _showEmptyStateForCategory(AttachmentCategory category) {
    sounds.playTap();
    if (category == AttachmentCategory.audio) {
      setState(() {
        _emptyStateAlert = const EmptyStateAlert(
          category: AttachmentCategory.audio,
          title: 'No Audio Files Found',
          message:
              'No compatible music or voice recordings (.mp3, .wav, .m4a, etc.) were selected from your device storage. To browse all files, you can use the "More" option.',
        );
      });
      _showToast('No audio files found or selected on device.');
    } else if (category == AttachmentCategory.documents) {
      setState(() {
        _emptyStateAlert = const EmptyStateAlert(
          category: AttachmentCategory.documents,
          title: 'No Documents Found',
          message:
              'No document or PDF files (.pdf, .doc, .docx, .txt, .xls, .xlsx) were selected from your device storage. To browse all files, you can use the "More" option.',
        );
      });
      _showToast('No documents or PDF files found or selected on device.');
    } else if (category == AttachmentCategory.media) {
      setState(() {
        _emptyStateAlert = const EmptyStateAlert(
          category: AttachmentCategory.media,
          title: 'No Photos or Videos Found',
          message:
              'No photo or video files were selected from your device gallery. To browse all files, you can use the "More" option.',
        );
      });
      _showToast('No photos or videos found or selected on device.');
    }
  }

  Future<void> _dispatchValidatedFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeHint,
  }) async {
    final mType = inferMediaType(fileName, mimeHint);
    final resolvedMime = mimeForMedia(fileName, mType, mimeHint);

    final limitKind = switch (mType) {
      MediaType.video => UploadFileKind.video,
      MediaType.image => UploadFileKind.image,
      MediaType.audio => UploadFileKind.audio,
      MediaType.pdf || MediaType.document => UploadFileKind.document,
      MediaType.file => UploadFileKind.any,
    };

    final check = validateUploadFile(
      fileName: fileName,
      sizeBytes: bytes.length,
      mimeType: resolvedMime,
      kind: limitKind,
    );
    if (!check.valid) {
      _showToast(check.reason ?? 'Skipped unsafe file: $fileName');
      return;
    }

    final sigCat = switch (mType) {
      MediaType.image => ExpectedSignatureCategory.image,
      MediaType.video => ExpectedSignatureCategory.video,
      MediaType.pdf => ExpectedSignatureCategory.pdf,
      MediaType.audio => ExpectedSignatureCategory.audio,
      _ => ExpectedSignatureCategory.other,
    };
    if (!verifyFileSignatureBytes(bytes, sigCat, mimeType: resolvedMime)) {
      _showToast(
        'Skipped $fileName: file signature does not match declared format.',
      );
      return;
    }

    final dataUrl = 'data:$resolvedMime;base64,${base64Encode(bytes)}';
    final media = SharedMedia(
      id: 'med_${DateTime.now().millisecondsSinceEpoch}_${fileName.hashCode}',
      chatId: widget.chatId,
      senderId: 'me',
      type: mType,
      url: dataUrl,
      name: fileName,
      size: formatFileSize(bytes.length),
      timestamp: 'Just now',
      mimeType: resolvedMime,
    );

    sounds.playSend();
    try {
      backendService.sendMessage(widget.chatId, '', media: media);
      _reloadMessages();
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to send attachment');
    }
  }

  Future<void> _pickMediaGallery() async {
    sounds.playTap();
    setState(() => _showAttachMenu = false);
    try {
      final picked = await _imagePicker.pickMedia(
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 70,
      );
      if (picked == null) {
        _showEmptyStateForCategory(AttachmentCategory.media);
        return;
      }
      final bytes = await picked.readAsBytes();
      await _dispatchValidatedFile(
        fileName: picked.name,
        bytes: bytes,
        mimeHint: picked.mimeType ?? '',
      );
    } catch (_) {
      _showToast('Unable to access device gallery.');
    }
  }

  Future<void> _pickDocuments() async {
    sounds.playTap();
    setState(() => _showAttachMenu = false);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'txt',
          'xls',
          'xlsx',
          'ppt',
          'pptx',
          'csv',
          'rtf',
          'odt',
        ],
        allowMultiple: true,
        withData: true,
      );
      if (res == null || res.files.isEmpty) {
        _showEmptyStateForCategory(AttachmentCategory.documents);
        return;
      }
      for (final file in res.files) {
        Uint8List? bytes = file.bytes;
        if (bytes == null && file.path != null) {
          bytes = await File(file.path!).readAsBytes();
        }
        if (bytes != null) {
          await _dispatchValidatedFile(
            fileName: file.name,
            bytes: bytes,
            mimeHint: '',
          );
        }
      }
    } catch (_) {
      _showToast('Unable to select document.');
    }
  }

  Future<void> _pickAudio() async {
    sounds.playTap();
    setState(() => _showAttachMenu = false);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: true,
        withData: true,
      );
      if (res == null || res.files.isEmpty) {
        _showEmptyStateForCategory(AttachmentCategory.audio);
        return;
      }
      for (final file in res.files) {
        Uint8List? bytes = file.bytes;
        if (bytes == null && file.path != null) {
          bytes = await File(file.path!).readAsBytes();
        }
        if (bytes != null) {
          await _dispatchValidatedFile(
            fileName: file.name,
            bytes: bytes,
            mimeHint: '',
          );
        }
      }
    } catch (_) {
      _showToast('Unable to select audio file.');
    }
  }

  Future<void> _pickAllFiles() async {
    sounds.playTap();
    setState(() => _showAttachMenu = false);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      for (final file in res.files) {
        Uint8List? bytes = file.bytes;
        if (bytes == null && file.path != null) {
          bytes = await File(file.path!).readAsBytes();
        }
        if (bytes != null) {
          await _dispatchValidatedFile(
            fileName: file.name,
            bytes: bytes,
            mimeHint: '',
          );
        }
      }
    } catch (_) {
      _showToast('Unable to select file.');
    }
  }

  Future<void> _exportChatHistory(String titleName) async {
    final lines = _messages.map((m) {
      final who = m.senderId == 'me' ? 'You' : (m.senderName ?? titleName);
      final body = m.text.isNotEmpty
          ? m.text
          : (m.media != null ? '[${m.media!.type.value}: ${m.media!.name}]' : '');
      return '[${m.timestamp}] $who: $body';
    }).join('\n');

    final exportText = lines.isNotEmpty ? lines : 'No messages yet.';
    await Clipboard.setData(ClipboardData(text: exportText));
    try {
      final dir = await getTemporaryDirectory();
      final slug = titleName
          .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')
          .toLowerCase();
      final file = File('${dir.path}/${slug}_chat.txt');
      await file.writeAsString(exportText);
    } catch (_) {
      // Clipboard export still succeeded
    }
    _showToast('Chat history exported');
  }

  void _handleHeaderMenuAction(String value, String titleName) {
    final contact = _contact;
    if (value == 'details' && contact != null) {
      widget.onOpenPersonInfo(contact);
    } else if (value == 'disappearing' && contact != null) {
      setState(() => _showDisappearingModal = true);
    } else if (value == 'customer' && contact != null) {
      sounds.playTap();
      backendService.toggleContactCustomer(contact.id);
      _reloadMessages();
    } else if (value == 'wallpaper') {
      setState(() => _showWallpaperModal = true);
    } else if (value == 'clear') {
      sounds.playTap();
      setState(() => _showClearChatModal = true);
    } else if (value == 'export') {
      unawaited(_exportChatHistory(titleName));
    } else if (value == 'block' && contact != null) {
      backendService.toggleBlockContact(contact.id);
      _reloadMessages();
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = _contact;
    final group = _group;
    final titleName = contact?.savedName ?? group?.name ?? 'Chat';
    final isRemoteTyping =
        contact != null && backendService.isContactTyping(contact.id);
    final subtitle = contact != null
        ? (contact.isBlocked
            ? 'Blocked'
            : (isRemoteTyping
                ? '${contact.savedName} is typing...'
                : (contact.isOnline
                    ? 'Active now'
                    : 'Last seen ${contact.lastSeen}')))
        : (group != null ? '${group.memberIds.length} members' : '');

    ChatMessage? pinnedMessage;
    for (final m in _messages) {
      if (m.isPinned == true) {
        pinnedMessage = m;
        break;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ChatWallpaperBackground(
            wallpaper: _wallpaper,
            customImageProvider: resolveChatImageProvider(
              _wallpaper.customImageUrl,
              MediaUrlContext.wallpaper,
            ),
            child: Column(
              children: [
                ChatHeaderBar(
                  contact: contact,
                  group: group,
                  titleName: titleName,
                  subtitle: subtitle,
                  isRemoteTyping: isRemoteTyping,
                  onBack: widget.onBack,
                  onOpenPersonInfo: widget.onOpenPersonInfo,
                  onMenuAction: (v) => _handleHeaderMenuAction(v, titleName),
                ),

                // Pinned Message Banner
                if (pinnedMessage != null)
                  InkWell(
                    onTap: () {
                      sounds.playTap();
                      setState(() => _selectedMessageForMenu = pinnedMessage);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        color: Color.fromRGBO(56, 42, 40, 0.95),
                        border: Border(
                          bottom: BorderSide(color: AppColors.cardElevated),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Pinned Message:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              pinnedMessage.text.isNotEmpty
                                  ? pinnedMessage.text
                                  : 'Shared Attachment',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Options',
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: 'monospace',
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Message Feed Canvas
                Expanded(
                  child: _isInitialLoading
                      ? const SingleChildScrollView(
                          child: ChatMessageSkeleton(),
                        )
                      : ListView(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 16,
                          ),
                          children: [
                            Center(
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color.fromRGBO(56, 42, 40, 0.60),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color.fromRGBO(
                                      255,
                                      255,
                                      255,
                                      0.10,
                                    ),
                                  ),
                                ),
                                child: const Text(
                                  'WELLNESS END-TO-END ENCRYPTED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 0.6,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ),
                            ..._messages.map(
                              (msg) => ChatMessageBubble(
                                message: msg,
                                isGroupChat: group != null,
                                onLongPressMessage: (m) =>
                                    setState(() => _selectedMessageForMenu = m),
                                onOpenPdf: widget.onOpenPdf,
                                onOpenImage: widget.onOpenImage,
                              ),
                            ),
                            if (isRemoteTyping)
                              TypingIndicatorBubble(
                                label: '${contact.savedName} is typing...',
                              ),
                          ],
                        ),
                ),

                // Blocked Contact Notice
                if (contact != null && contact.isBlocked)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color.fromRGBO(69, 10, 10, 0.85),
                      border: Border(
                        top: BorderSide(
                          color: Color.fromRGBO(127, 29, 29, 0.50),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 16,
                                color: Color(0xFFFCA5A5),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'You have blocked this contact. Unblock to message.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFFECACA),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            sounds.playTap();
                            backendService.unblockContact(contact.id);
                            _reloadMessages();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7F1D1D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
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

                // Replying Banner
                if (_replyingTo != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.cardSurface,
                      border: Border(
                        top: BorderSide(color: AppColors.cardElevated),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Replying to ${_replyingTo!.senderName ?? (_replyingTo!.senderId == 'me' ? 'Yourself' : 'Contact')}:',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              Text(
                                _replyingTo!.text.isNotEmpty
                                    ? _replyingTo!.text
                                    : (_replyingTo!.media?.name ??
                                        'Shared Attachment'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _replyingTo = null),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Bottom Input Bar
                ChatComposerBar(
                  inputController: _inputController,
                  isRecording: _isRecording,
                  recordSeconds: _recordSeconds,
                  showAttachMenu: _showAttachMenu,
                  onToggleAttachMenu: () =>
                      setState(() => _showAttachMenu = !_showAttachMenu),
                  onInputChanged: (value) {
                    backendService.setTypingState(
                      widget.chatId,
                      value.trim().isNotEmpty,
                    );
                    setState(() {});
                  },
                  onSend: _handleSend,
                  onStartRecording: _handleStartRecording,
                  onCancelRecording: _handleCancelRecording,
                  onSendVoiceNote: _handleSendVoiceNote,
                ),
              ],
            ),
          ),

          // Attachment Backdrop & Popover Menu
          if (_showAttachMenu)
            ChatAttachMenu(
              onDismiss: () => setState(() => _showAttachMenu = false),
              onPickMedia: _pickMediaGallery,
              onPickDocuments: _pickDocuments,
              onPickAudio: _pickAudio,
              onPickAllFiles: _pickAllFiles,
            ),

          // Disappearing Messages Configuration Modal
          if (_showDisappearingModal && contact != null)
            DisappearingMessagesModal(
              contact: contact,
              onClose: () => setState(() => _showDisappearingModal = false),
              onUpdated: _reloadMessages,
            ),

          // Chat Wallpaper Customizer Modal
          if (_showWallpaperModal)
            ChatWallpaperModal(
              onClose: () => setState(() => _showWallpaperModal = false),
              onUpdated: () {
                setState(() => _wallpaper = backendService.getChatWallpaper());
              },
            ),

          // Clear Chat Confirmation Modal
          if (_showClearChatModal)
            ClearChatModal(
              isOpen: _showClearChatModal,
              onClose: () => setState(() => _showClearChatModal = false),
              onConfirmClear: (keepStarred) {
                backendService.clearChat(widget.chatId, keepStarred);
                _reloadMessages();
                setState(() => _showClearChatModal = false);
              },
              contactName: titleName,
              totalMessagesCount: _messages.length,
              starredMessagesCount:
                  _messages.where((m) => m.isStarred).length,
            ),

          // Message Long-Press Context Menu
          if (_selectedMessageForMenu != null)
            ChatMessageOptionsModal(
              targetMessage: _selectedMessageForMenu!,
              onClose: () => setState(() => _selectedMessageForMenu = null),
              onReaction: (emoji) {
                final id = _selectedMessageForMenu!.id;
                setState(() => _selectedMessageForMenu = null);
                _handleReaction(id, emoji);
              },
              onReply: () {
                setState(() {
                  _replyingTo = _selectedMessageForMenu;
                  _selectedMessageForMenu = null;
                });
              },
              onRequestDelete: () {
                setState(() {
                  _messageToDelete = _selectedMessageForMenu;
                  _selectedMessageForMenu = null;
                });
              },
              onToggleStar: () {
                final id = _selectedMessageForMenu!.id;
                setState(() => _selectedMessageForMenu = null);
                _handleToggleStar(id);
              },
              onTogglePin: () {
                final id = _selectedMessageForMenu!.id;
                final isPinned = backendService.togglePinMessage(id);
                _reloadMessages();
                setState(() => _selectedMessageForMenu = null);
                _showToast(
                  isPinned
                      ? 'Message pinned to conversation top'
                      : 'Message unpinned',
                );
              },
            ),

          // Secondary Delete Choice Modal
          if (_messageToDelete != null)
            ChatDeleteChoiceModal(
              targetMessage: _messageToDelete!,
              currentRole: backendService.getCurrentRole(),
              onDismiss: () => setState(() => _messageToDelete = null),
              onDeleteForEveryone: () {
                sounds.playTap();
                final id = _messageToDelete!.id;
                try {
                  backendService.deleteMessageForEveryone(id);
                  _reloadMessages();
                  setState(() => _messageToDelete = null);
                  _showToast('Message deleted for everyone');
                } catch (err) {
                  setState(() => _messageToDelete = null);
                  final msg =
                      err.toString().replaceFirst('Exception: ', '').trim();
                  _showToast(
                    msg.isNotEmpty
                        ? msg
                        : 'Unable to delete message for everyone',
                  );
                }
              },
              onDeleteForMe: () {
                sounds.playTap();
                final id = _messageToDelete!.id;
                backendService.deleteMessageForMe(id);
                _reloadMessages();
                setState(() => _messageToDelete = null);
                _showToast('Message deleted for you');
              },
            ),

          // Empty State Alert Dialog
          if (_emptyStateAlert != null)
            ChatEmptyAttachmentAlertModal(
              alert: _emptyStateAlert!,
              onDismiss: () => setState(() => _emptyStateAlert = null),
              onBrowseAllFiles: () {
                setState(() => _emptyStateAlert = null);
                unawaited(_pickAllFiles());
              },
            ),

          // Floating Toast Notification
          if (_toastMessage != null)
            Positioned(
              bottom: 84,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(56, 42, 40, 0.95),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.accentPrimary),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.45),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.accentLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _toastMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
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

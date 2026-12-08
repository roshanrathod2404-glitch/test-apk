import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import '../utils/wallpaper_styles.dart';
import 'standard_user_coach_details_modal.dart';
import 'standard_user_wallpaper_modal.dart';
import 'typing_indicator.dart';
import 'voice_message_player.dart';

const String _kAdminChatId = 'c_admin';

/// Direct 1-on-1 Sir Coach conversation screen for Standard Users,
/// matching src/components/StandardUserCoachChat.tsx.
class StandardUserCoachChat extends StatefulWidget {
  final VoidCallback onBack;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const StandardUserCoachChat({
    super.key,
    required this.onBack,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<StandardUserCoachChat> createState() => _StandardUserCoachChatState();
}

class _StandardUserCoachChatState extends State<StandardUserCoachChat> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();

  late List<ChatMessage> _messages;
  Contact? _coach;
  late AdminActivityState _adminActivity;
  int _nowTick = DateTime.now().millisecondsSinceEpoch;
  late ChatWallpaperConfig _userWallpaper;

  bool _showAttachMenu = false;
  CoachDetailsTab? _detailsModalTab;
  bool _showWallpaperModal = false;
  bool _showClearConfirm = false;
  String? _toastMessage;

  // Voice recording state
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordingTimer;
  Timer? _statusTimer;
  Timer? _toastTimer;
  VoidCallback? _unsubscribe;
  int _prevMessageCount = 0;
  bool _prevCoachTyping = false;

  @override
  void initState() {
    super.initState();
    _messages = backendService.getMessagesForChat(_kAdminChatId);
    _prevMessageCount = _messages.length;
    _prevCoachTyping = backendService.isCoachTyping(_nowTick);
    _coach = backendService.getContactById(_kAdminChatId);
    _adminActivity = backendService.getAdminActivity();
    _userWallpaper = backendService.getUserChatWallpaper();

    backendService.setActiveChat(_kAdminChatId);
    _syncState();
    _unsubscribe = backendService.subscribe(_syncState);
    _statusTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      _prevCoachTyping = backendService.isCoachTyping(now);
      setState(() {
        _adminActivity = backendService.getAdminActivity();
        _nowTick = now;
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    backendService.setTypingState(_kAdminChatId, false);
    backendService.setActiveChat(null);
    _unsubscribe?.call();
    _statusTimer?.cancel();
    _recordingTimer?.cancel();
    _toastTimer?.cancel();
    unawaited(_audioRecorder.dispose());
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncState() {
    if (!mounted) return;
    backendService.markChatAsRead(_kAdminChatId);
    final nextMessages = backendService.getMessagesForChat(_kAdminChatId);
    final countChanged = nextMessages.length != _prevMessageCount;
    _prevMessageCount = nextMessages.length;

    final now = DateTime.now().millisecondsSinceEpoch;
    final nextCoachTyping = backendService.isCoachTyping(now);
    final typingAppeared = nextCoachTyping && !_prevCoachTyping;
    _prevCoachTyping = nextCoachTyping;

    setState(() {
      _messages = nextMessages;
      _coach = backendService.getContactById(_kAdminChatId);
      _adminActivity = backendService.getAdminActivity();
      _userWallpaper = backendService.getUserChatWallpaper();
      _nowTick = now;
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

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  ImageProvider? _resolveWallpaperProvider(String? rawUrl) {
    final safeUrl = sanitizeMediaUrl(rawUrl, MediaUrlContext.wallpaper);
    if (safeUrl.isEmpty) return null;
    if (safeUrl.startsWith('data:image/')) {
      final commaIdx = safeUrl.indexOf(',');
      if (commaIdx > 0) {
        try {
          return MemoryImage(base64Decode(safeUrl.substring(commaIdx + 1)));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    if (safeUrl.startsWith('https://')) {
      return NetworkImage(safeUrl);
    }
    return null;
  }

  void _handleSend() {
    final trimmed = _inputController.text.trim();
    if (trimmed.isEmpty) return;
    try {
      sounds.playSend();
      backendService.sendMessage(_kAdminChatId, trimmed);
      _inputController.clear();
      setState(() {});
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to send message');
    }
  }

  Future<void> _handleStartRecording() async {
    sounds.playTap();
    backendService.setTypingState(_kAdminChatId, false);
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
      _showToast('Microphone recording unavailable on this device.');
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
      final now = TimeOfDay.now();
      final ts =
          '${now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod}:${now.minute.toString().padLeft(2, '0')} ${now.period == DayPeriod.am ? 'AM' : 'PM'}';
      final voiceMedia = SharedMedia(
        id: 'voice_${DateTime.now().millisecondsSinceEpoch}',
        chatId: _kAdminChatId,
        senderId: 'me',
        type: MediaType.audio,
        url: dataUrl,
        name: 'Voice Message (${duration}s)',
        size: '${(bytes.length / 1024).round().clamp(1, 99999)} KB',
        timestamp: ts,
        durationSec: duration,
      );
      sounds.playSend();
      backendService.sendMessage(_kAdminChatId, '', media: voiceMedia);
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to send voice message');
    }
  }

  String _mimeForMedia(String ext, MediaType type) {
    switch (type) {
      case MediaType.image:
        if (ext == 'png') return 'image/png';
        if (ext == 'webp') return 'image/webp';
        if (ext == 'gif') return 'image/gif';
        return 'image/jpeg';
      case MediaType.video:
        if (ext == 'webm') return 'video/webm';
        if (ext == 'mov') return 'video/quicktime';
        return 'video/mp4';
      case MediaType.pdf:
        return 'application/pdf';
      case MediaType.audio:
        if (ext == 'mp3') return 'audio/mpeg';
        if (ext == 'wav') return 'audio/wav';
        if (ext == 'ogg') return 'audio/ogg';
        return 'audio/m4a';
      case MediaType.document:
      case MediaType.file:
        if (ext == 'csv') return 'text/csv';
        if (ext == 'txt') return 'text/plain';
        return 'application/octet-stream';
    }
  }

  Future<void> _dispatchPickedFile({
    required String fileName,
    required List<int> rawBytes,
    required String mimeHint,
    MediaType? overrideType,
  }) async {
    final bytes = rawBytes is Uint8List ? rawBytes : Uint8List.fromList(rawBytes);
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    final mimeLower = mimeHint.toLowerCase();

    final isVideo = overrideType == MediaType.video ||
        mimeLower.startsWith('video/') ||
        ['mp4', 'mov', 'm4v', 'webm', '3gp', 'mkv', 'avi'].contains(ext);
    final isImage = !isVideo &&
        (overrideType == MediaType.image ||
            mimeLower.startsWith('image/') ||
            ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'].contains(ext));
    final isPdf = !isVideo &&
        !isImage &&
        (mimeLower == 'application/pdf' || ext == 'pdf');
    final isAudio = !isVideo &&
        !isImage &&
        !isPdf &&
        (overrideType == MediaType.audio ||
            mimeLower.startsWith('audio/') ||
            ['mp3', 'wav', 'm4a', 'ogg', 'aac'].contains(ext));

    final mediaType = isVideo
        ? MediaType.video
        : isImage
            ? MediaType.image
            : isPdf
                ? MediaType.pdf
                : isAudio
                    ? MediaType.audio
                    : MediaType.file;

    final limitKind = switch (mediaType) {
      MediaType.video => UploadFileKind.video,
      MediaType.image => UploadFileKind.image,
      MediaType.audio => UploadFileKind.audio,
      _ => UploadFileKind.document,
    };

    final resolvedMime =
        mimeHint.isNotEmpty ? mimeHint : _mimeForMedia(ext, mediaType);

    final validation = validateUploadFile(
      fileName: fileName,
      sizeBytes: bytes.length,
      mimeType: resolvedMime,
      kind: limitKind,
    );
    if (!validation.valid) {
      _showToast(validation.reason ?? 'File blocked for security.');
      return;
    }

    final sigCat = switch (mediaType) {
      MediaType.image => ExpectedSignatureCategory.image,
      MediaType.video => ExpectedSignatureCategory.video,
      MediaType.pdf => ExpectedSignatureCategory.pdf,
      MediaType.audio => ExpectedSignatureCategory.audio,
      _ => ExpectedSignatureCategory.other,
    };

    if (!verifyFileSignatureBytes(bytes, sigCat, mimeType: resolvedMime)) {
      _showToast('File signature did not match the declared file type.');
      return;
    }

    final kb = (bytes.length / 1024).round().clamp(1, 999999);
    final sizeLabel =
        kb > 1024 ? '${(kb / 1024).toStringAsFixed(1)} MB' : '$kb KB';

    final url = 'data:$resolvedMime;base64,${base64Encode(bytes)}';
    final now = TimeOfDay.now();
    final ts =
        '${now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod}:${now.minute.toString().padLeft(2, '0')} ${now.period == DayPeriod.am ? 'AM' : 'PM'}';

    final media = SharedMedia(
      id: 'med_${DateTime.now().millisecondsSinceEpoch}',
      chatId: _kAdminChatId,
      senderId: 'me',
      type: mediaType,
      url: url,
      name: fileName,
      size: sizeLabel,
      timestamp: ts,
    );

    sounds.playSend();
    try {
      backendService.sendMessage(_kAdminChatId, '', media: media);
    } catch (err) {
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      _showToast(msg.isNotEmpty ? msg : 'Unable to send attachment');
    }
  }

  Future<void> _pickPhoto() async {
    setState(() => _showAttachMenu = false);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 70,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _dispatchPickedFile(
        fileName: picked.name,
        rawBytes: bytes,
        mimeHint: picked.mimeType ?? 'image/jpeg',
        overrideType: MediaType.image,
      );
    } catch (_) {
      _showToast('Unable to select photo.');
    }
  }

  Future<void> _pickVideo() async {
    setState(() => _showAttachMenu = false);
    try {
      final picked = await _imagePicker.pickVideo(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _dispatchPickedFile(
        fileName: picked.name,
        rawBytes: bytes,
        mimeHint: picked.mimeType ?? 'video/mp4',
        overrideType: MediaType.video,
      );
    } catch (_) {
      _showToast('Unable to select video.');
    }
  }

  Future<void> _pickDocuments() async {
    setState(() => _showAttachMenu = false);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'doc', 'docx', 'txt', 'csv'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.bytes == null) return;
      await _dispatchPickedFile(
        fileName: file.name,
        rawBytes: file.bytes!,
        mimeHint: '',
      );
    } catch (_) {
      _showToast('Unable to select document.');
    }
  }

  Future<void> _pickAudio() async {
    setState(() => _showAttachMenu = false);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      if (file.bytes == null) return;
      await _dispatchPickedFile(
        fileName: file.name,
        rawBytes: file.bytes!,
        mimeHint: '',
        overrideType: MediaType.audio,
      );
    } catch (_) {
      _showToast('Unable to select audio file.');
    }
  }

  Widget _buildCoachAvatar(String safeAvatar) {
    if (safeAvatar.startsWith('data:image/')) {
      final commaIdx = safeAvatar.indexOf(',');
      if (commaIdx > 0) {
        try {
          return Image.memory(
            base64Decode(safeAvatar.substring(commaIdx + 1)),
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Text('S'),
          );
        } catch (_) {}
      }
    } else if (safeAvatar.startsWith('https://')) {
      return Image.network(
        safeAvatar,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Text('S'),
      );
    }
    return const Text(
      'S',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textBright,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminStatusText = formatAdminLastSeen(_adminActivity, _nowTick);
    final isCoachTyping = backendService.isCoachTyping(_nowTick);
    final safeCoachAvatar =
        sanitizeMediaUrl(_coach?.avatar, MediaUrlContext.avatar);

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ChatWallpaperBackground(
            wallpaper: _userWallpaper,
            customImageProvider:
                _resolveWallpaperProvider(_userWallpaper.customImageUrl),
            child: Column(
              children: [
                // Header
                Container(
                  constraints: const BoxConstraints(minHeight: 58),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: Color.fromRGBO(30, 23, 22, 0.95),
                    border: Border(
                      bottom: BorderSide(
                        color: Color.fromRGBO(255, 255, 255, 0.1),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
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
                            color: AppColors.accentLight,
                          ),
                          tooltip: 'Back to Home Dashboard',
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              sounds.playTap();
                              setState(
                                () => _detailsModalTab = CoachDetailsTab.info,
                              );
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: AppColors.cardSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color.fromRGBO(
                                            193,
                                            160,
                                            148,
                                            0.3,
                                          ),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      alignment: Alignment.center,
                                      child: _buildCoachAvatar(safeCoachAvatar),
                                    ),
                                    if (_adminActivity.isOnline)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF8FC18B),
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
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Sir',
                                        style: GoogleFonts.outfit(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textBright,
                                          height: 1.15,
                                        ),
                                      ),
                                      if (isCoachTyping)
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
                                                'Sir is typing...',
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
                                          adminStatusText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: _adminActivity.isOnline
                                                ? FontWeight.w500
                                                : FontWeight.w400,
                                            color: _adminActivity.isOnline
                                                ? const Color(0xFF9BD196)
                                                : AppColors.accentLight,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            size: 20,
                            color: AppColors.accentLight,
                          ),
                          tooltip: 'Chat options',
                          color: AppColors.cardDark,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AppColors.borderWarm),
                          ),
                          onOpened: () => sounds.playTap(),
                          onSelected: (val) {
                            sounds.playTap();
                            if (val == 'details') {
                              setState(
                                () => _detailsModalTab = CoachDetailsTab.info,
                              );
                            } else if (val == 'media') {
                              setState(
                                () => _detailsModalTab = CoachDetailsTab.media,
                              );
                            } else if (val == 'wallpaper') {
                              setState(() => _showWallpaperModal = true);
                            } else if (val == 'clear') {
                              setState(() => _showClearConfirm = true);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem<String>(
                              value: 'details',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'View Contact Details',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(height: 1),
                            const PopupMenuItem<String>(
                              value: 'media',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Shared Media & Files',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(height: 1),
                            const PopupMenuItem<String>(
                              value: 'wallpaper',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.palette_outlined,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Chat Wallpaper & Theme',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(height: 1),
                            const PopupMenuItem<String>(
                              value: 'clear',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                    color: Color(0xFFFCA5A5),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Clear Chat',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFFCA5A5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Scrollable Message Thread
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Center(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cardDark,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.borderWarm),
                          ),
                          child: const Text(
                            'Direct Coach Conversation',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                      if (_messages.isEmpty && !isCoachTyping)
                        Center(
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 320),
                            margin: const EdgeInsets.only(top: 32),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(38, 30, 28, 0.85),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            child: const Column(
                              children: [
                                Text(
                                  'Start a conversation with Sir',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textBright,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Send a message, photo, video, or voice note anytime.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ..._messages.map(_buildMessageBubble),
                      if (isCoachTyping)
                        const TypingIndicatorBubble(label: 'Sir is typing...'),
                    ],
                  ),
                ),

                // Pinned Bottom Composer
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.bgHeader,
                    border: Border(
                      top: BorderSide(
                        color: Color.fromRGBO(255, 255, 255, 0.1),
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: _isRecording
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton.icon(
                                  onPressed: _handleCancelRecording,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Cancel',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color.fromRGBO(
                                      69,
                                      10,
                                      10,
                                      0.6,
                                    ),
                                    foregroundColor: const Color(0xFFFCA5A5),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                Text(
                                  'Recording 0:${_recordSeconds < 10 ? '0$_recordSeconds' : _recordSeconds}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    color: AppColors.textBright,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: _handleSendVoiceNote,
                                  icon: const Icon(Icons.send_rounded, size: 14),
                                  label: const Text(
                                    'Send',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentPrimary,
                                    foregroundColor: AppColors.textBright,
                                    elevation: 0,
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
                                  setState(
                                    () => _showAttachMenu = !_showAttachMenu,
                                  );
                                },
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2A201F),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.borderWarm,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    _showAttachMenu
                                        ? Icons.close_rounded
                                        : Icons.attach_file_rounded,
                                    size: 18,
                                    color: const Color(0xFFD8C4BC),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _inputController,
                                  maxLength: 4000,
                                  onChanged: (value) {
                                    backendService.setTypingState(
                                      _kAdminChatId,
                                      value.trim().isNotEmpty,
                                    );
                                    setState(() {});
                                  },
                                  onSubmitted: (_) => _handleSend(),
                                  textInputAction: TextInputAction.send,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textBright,
                                  ),
                                  decoration: InputDecoration(
                                    counterText: '',
                                    filled: true,
                                    fillColor: AppColors.cardDark,
                                    hintText: 'Message Sir...',
                                    hintStyle: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textDim,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 11,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppColors.borderWarm,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppColors.borderWarm,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(999),
                                      borderSide: const BorderSide(
                                        color: AppColors.accentPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _inputController.text.trim().isNotEmpty
                                  ? InkWell(
                                      onTap: _handleSend,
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
                                          size: 18,
                                          color: AppColors.textBright,
                                        ),
                                      ),
                                    )
                                  : InkWell(
                                      onTap: _handleStartRecording,
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2A201F),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.borderWarm,
                                          ),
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
                ),
              ],
            ),
          ),

          // Attachment Menu Popover
          if (_showAttachMenu) ...[
            GestureDetector(
              onTap: () => setState(() => _showAttachMenu = false),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.4)),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 76,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderWarm),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.55),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _AttachOptionTile(
                            icon: Icons.image_outlined,
                            label: 'Photo',
                            onTap: _pickPhoto,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _AttachOptionTile(
                            icon: Icons.videocam_outlined,
                            label: 'Video',
                            onTap: _pickVideo,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _AttachOptionTile(
                            icon: Icons.description_outlined,
                            label: 'Report PDF',
                            onTap: _pickDocuments,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _AttachOptionTile(
                            icon: Icons.music_note_outlined,
                            label: 'Audio',
                            onTap: _pickAudio,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Slide-over Coach Contact Details & Shared Media
          if (_detailsModalTab != null)
            StandardUserCoachDetailsModal(
              coach: _coach,
              adminActivity: _adminActivity,
              messages: _messages,
              initialTab: _detailsModalTab!,
              onClose: () => setState(() => _detailsModalTab = null),
              onOpenWallpaper: () {
                setState(() {
                  _detailsModalTab = null;
                  _showWallpaperModal = true;
                });
              },
              onOpenPdf: widget.onOpenPdf,
              onOpenImage: widget.onOpenImage,
            ),

          // Isolated User Wallpaper Modal
          if (_showWallpaperModal)
            StandardUserWallpaperModal(
              initialConfig: _userWallpaper,
              onSave: (nextConfig) {
                final saved = backendService.setUserChatWallpaper(
                  type: nextConfig.type,
                  presetId: nextConfig.presetId,
                  customImageUrl: nextConfig.customImageUrl,
                  clearCustomImageUrl: nextConfig.customImageUrl == null,
                  dimLevel: nextConfig.dimLevel,
                  blur: nextConfig.blur,
                );
                setState(() => _userWallpaper = saved);
                _showToast('Chat wallpaper updated');
              },
              onClose: () => setState(() => _showWallpaperModal = false),
            ),

          // Clear Chat Confirmation Modal
          if (_showClearConfirm)
            Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => setState(() => _showClearConfirm = false),
                  child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF221A19),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderWarm),
                          boxShadow: const [
                            BoxShadow(
                              color: Color.fromRGBO(0, 0, 0, 0.55),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Clear chat messages?',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textBright,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'This removes messages from your local conversation view with Sir.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => setState(
                                      () => _showClearConfirm = false,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2A201F),
                                      foregroundColor: AppColors.accentLight,
                                      side: const BorderSide(
                                        color: AppColors.borderWarm,
                                      ),
                                      minimumSize: const Size.fromHeight(44),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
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
                                  child: ElevatedButton(
                                    onPressed: () {
                                      sounds.playTap();
                                      backendService.clearChat(
                                        _kAdminChatId,
                                        false,
                                      );
                                      setState(
                                        () => _showClearConfirm = false,
                                      );
                                      _showToast('Chat cleared');
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color.fromRGBO(
                                        127,
                                        29,
                                        29,
                                        0.75,
                                      ),
                                      foregroundColor: const Color(0xFFFEE2E2),
                                      elevation: 0,
                                      minimumSize: const Size.fromHeight(44),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Clear Chat',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

          // Instant Feedback Toast
          if (_toastMessage != null)
            Positioned(
              bottom: 80,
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
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color.fromRGBO(193, 160, 148, 0.3),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.45),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Text(
                      _toastMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textBright,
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

  Widget _buildMessageBubble(ChatMessage msg) {
    if (msg.senderId == 'system') {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderWarm),
          ),
          child: Text(
            msg.text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.accentLight),
          ),
        ),
      );
    }

    final isMe = msg.senderId == 'me';
    final media = msg.media;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.84,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isMe ? const Color(0xFF553C37) : AppColors.cardDark,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isMe ? 16 : 4),
                bottomRight: Radius.circular(isMe ? 4 : 16),
              ),
              border: Border.all(
                color: isMe
                    ? const Color.fromRGBO(255, 255, 255, 0.1)
                    : AppColors.borderSubtle,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (media != null) _buildMediaContent(media, isMe),
                if (msg.text.isNotEmpty)
                  Text(
                    msg.text,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: AppColors.textBright,
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      msg.timestamp,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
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
                            : AppColors.textMuted,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaContent(SharedMedia media, bool isMe) {
    if (media.type == MediaType.image) {
      final safeImg = sanitizeMediaUrl(media.url, MediaUrlContext.image);
      if (safeImg.isNotEmpty) {
        Widget imageWidget;
        if (safeImg.startsWith('data:image/')) {
          final commaIdx = safeImg.indexOf(',');
          imageWidget = commaIdx > 0
              ? Image.memory(
                  base64Decode(safeImg.substring(commaIdx + 1)),
                  fit: BoxFit.cover,
                )
              : const SizedBox.shrink();
        } else {
          imageWidget = Image.network(safeImg, fit: BoxFit.cover);
        }
        return GestureDetector(
          onTap: () => widget.onOpenImage(media.url, media.name),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color.fromRGBO(0, 0, 0, 0.25),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: imageWidget,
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
          border: Border.all(color: AppColors.borderMedium),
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
                style: const TextStyle(fontSize: 12, color: Color(0xFFD8C4BC)),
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
            color: const Color.fromRGBO(0, 0, 0, 0.4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color.fromRGBO(255, 255, 255, 0.1),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 120,
                color: Colors.black,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color.fromRGBO(145, 107, 96, 0.9),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 26,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      safeVid.startsWith('https://')
                          ? 'Tap to play video'
                          : 'Video attachment (${media.name})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        media.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      media.size,
                      style: const TextStyle(
                        fontSize: 11,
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

    if (media.type == MediaType.pdf) {
      return GestureDetector(
        onTap: () => widget.onOpenPdf(media),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(0, 0, 0, 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color.fromRGBO(193, 160, 148, 0.25),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.description_outlined,
                size: 18,
                color: Color(0xFFE3A06B),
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
                        color: AppColors.textBright,
                      ),
                    ),
                    Text(
                      '${media.size} · Tap to view',
                      style: const TextStyle(
                        fontSize: 11,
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

    if (media.type == MediaType.audio) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: VoiceMessagePlayer(media: media, isMe: isMe),
      );
    }

    // Generic document/file
    final safeFileUrl = sanitizeMediaUrl(media.url, MediaUrlContext.file);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(0, 0, 0, 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color.fromRGBO(193, 160, 148, 0.25),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.folder_outlined,
            size: 16,
            color: AppColors.accentLight,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              media.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textBright),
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
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
        ],
      ),
    );
  }
}

class _AttachOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _AttachOptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.bgDeep,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.accentLight),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

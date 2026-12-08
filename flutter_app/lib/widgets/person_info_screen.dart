import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'disappearing_messages_modal.dart';
import 'person_info_edit_modal.dart';
import 'person_info_media_view.dart';
import 'person_info_reports_section.dart';
import 'person_info_starred_view.dart';
import 'person_info_widgets.dart';
import 'profile_picture_modal.dart';

enum _PersonInfoView { main, media, starred }

/// Contact details, media archive, starred messages, customer classification,
/// report assignment/review, and blocking screen matching src/components/PersonInfoScreen.tsx.
class PersonInfoScreen extends StatefulWidget {
  final Contact contact;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenChat;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const PersonInfoScreen({
    super.key,
    required this.contact,
    required this.onBack,
    required this.onOpenChat,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<PersonInfoScreen> createState() => _PersonInfoScreenState();
}

class _PersonInfoScreenState extends State<PersonInfoScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  _PersonInfoView _activeView = _PersonInfoView.main;
  late Contact _contactState;
  late List<AssignedReport> _submittedReports;
  bool _copiedPhone = false;
  Timer? _copiedTimer;
  bool _showDisappearingModal = false;
  bool _showDpPreview = false;
  bool _showEditLocalModal = false;
  bool _showAssignModal = false;

  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
    _unsubscribe = backendService.subscribe(_syncFromBackend);
  }

  @override
  void didUpdateWidget(covariant PersonInfoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contact.id != widget.contact.id) {
      _activeView = _PersonInfoView.main;
      _loadInitialState();
    }
  }

  void _loadInitialState() {
    _contactState =
        backendService.getContactById(widget.contact.id) ?? widget.contact;
    _submittedReports = backendService.getReportsForContact(widget.contact.id);
  }

  void _syncFromBackend() {
    if (!mounted) return;
    final updated = backendService.getContactById(widget.contact.id);
    setState(() {
      if (updated != null) {
        _contactState = updated;
      }
      _submittedReports = backendService.getReportsForContact(widget.contact.id);
    });
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    _unsubscribe?.call();
    super.dispose();
  }

  Future<void> _pickAndSaveDirectAvatar() async {
    final result = await pickAndValidateContactAvatar(_imagePicker);
    if (!mounted || result.cancelled) return;
    if (result.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error!)),
      );
      return;
    }
    if (result.dataUrl != null) {
      backendService.updateContact(widget.contact.id, avatar: result.dataUrl);
      sounds.playChime();
      setState(() {
        _contactState = _contactState.copyWith(avatar: result.dataUrl);
      });
    }
  }

  void _handleCopyPhone() {
    if (_contactState.phone.isEmpty) return;
    unawaited(Clipboard.setData(ClipboardData(text: _contactState.phone)));
    sounds.playTap();
    setState(() => _copiedPhone = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedPhone = false);
      }
    });
  }

  void _handleToggleBlock() {
    sounds.playTap();
    final nextBlocked = backendService.toggleBlockContact(widget.contact.id);
    setState(() {
      _contactState = _contactState.copyWith(isBlocked: nextBlocked);
    });
  }

  void _handleToggleCustomer() {
    sounds.playTap();
    final nextCustomer =
        backendService.toggleContactCustomer(widget.contact.id);
    setState(() {
      _contactState = _contactState.copyWith(isCustomer: nextCustomer);
    });
  }

  void _handleSaveLocalContact({
    required String savedName,
    required String avatar,
    required bool isCustomer,
  }) {
    backendService.updateContact(
      widget.contact.id,
      savedName: savedName,
      avatar: avatar,
      isCustomer: isCustomer,
    );
    sounds.playChime();
    setState(() {
      _contactState = _contactState.copyWith(
        savedName: savedName,
        avatar: avatar,
        isCustomer: isCustomer,
      );
      _showEditLocalModal = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final allChatMessages =
        backendService.getMessagesForChat(widget.contact.id);
    final contactStarredMessages =
        backendService.getStarredMessagesForContact(widget.contact.id);

    final photosGivenByMe = allChatMessages
        .where((m) =>
            m.senderId == 'me' &&
            m.media != null &&
            (m.media!.type == MediaType.image ||
                m.media!.type == MediaType.video))
        .map((m) => m.media!)
        .toList();

    final photosGivenByThem = allChatMessages
        .where((m) =>
            m.senderId == widget.contact.id &&
            m.media != null &&
            (m.media!.type == MediaType.image ||
                m.media!.type == MediaType.video))
        .map((m) => m.media!)
        .toList();

    final documentsShared = allChatMessages
        .where((m) =>
            m.media != null &&
            (m.media!.type == MediaType.pdf ||
                m.media!.type == MediaType.document ||
                m.media!.type == MediaType.file ||
                m.media!.type == MediaType.audio))
        .map((m) => m.media!)
        .toList();

    final totalMediaFilesCount = photosGivenByThem.length +
        photosGivenByMe.length +
        documentsShared.length;

    if (_activeView == _PersonInfoView.media) {
      return PersonInfoMediaView(
        savedName: _contactState.savedName,
        photosGivenByThem: photosGivenByThem,
        photosGivenByMe: photosGivenByMe,
        documentsShared: documentsShared,
        onBack: () => setState(() => _activeView = _PersonInfoView.main),
        onOpenPdf: widget.onOpenPdf,
        onOpenImage: widget.onOpenImage,
      );
    }

    if (_activeView == _PersonInfoView.starred) {
      return PersonInfoStarredView(
        savedName: _contactState.savedName,
        starredMessages: contactStarredMessages,
        onBack: () => setState(() => _activeView = _PersonInfoView.main),
        onOpenChat: () => widget.onOpenChat(widget.contact.id),
        onToggleStarMessage: (id) => backendService.toggleStarMessage(id),
      );
    }

    final initials = contactInitialsFor(_contactState.actualName);
    final avatarProvider = resolvePersonImageProvider(
      _contactState.avatar,
      MediaUrlContext.avatar,
    );
    final firstName = _contactState.savedName.split(' ').first;
    final disappearing = _contactState.disappearingConfig;

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Sticky Header
              Container(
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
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
                            color: AppColors.textBright,
                          ),
                          tooltip: 'Back',
                        ),
                        const Text(
                          'Contact Information',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: AppColors.textBright,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            sounds.playTap();
                            setState(() => _showEditLocalModal = true);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: Color(0xFFD8C4BC),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Edit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD8C4BC),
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

              // Main Scroll Body
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // Profile Overview Card
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF251B1A), AppColors.bgDeep],
                        ),
                        border: Border(
                          bottom: BorderSide(color: AppColors.borderSubtle),
                        ),
                      ),
                      child: Column(
                        children: [
                          // DP Avatar + Quick Upload Camera Badge + Online Dot
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  sounds.playTap();
                                  setState(() => _showDpPreview = true);
                                },
                                onLongPress: () {
                                  sounds.playChime();
                                  setState(() => _showDpPreview = true);
                                },
                                child: Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2D2321),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF523B36),
                                      width: 2,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color.fromRGBO(0, 0, 0, 0.45),
                                        blurRadius: 16,
                                        offset: Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  alignment: Alignment.center,
                                  child: avatarProvider != null
                                      ? Image(
                                          image: avatarProvider,
                                          width: 96,
                                          height: 96,
                                          fit: BoxFit.cover,
                                        )
                                      : Text(
                                          initials,
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.5,
                                            color: AppColors.textBright,
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: InkWell(
                                  onTap: _pickAndSaveDirectAvatar,
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: AppColors.accentPrimary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.bgHeader,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 16,
                                      color: AppColors.textBright,
                                    ),
                                  ),
                                ),
                              ),
                              if (_contactState.isOnline &&
                                  !_contactState.isBlocked)
                                Positioned(
                                  top: 0,
                                  right: 4,
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4EAA78),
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
                          const SizedBox(height: 14),

                          // Saved Name & Customer Badge
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _contactState.savedName,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textBright,
                                  ),
                                ),
                              ),
                              if (_contactState.isCustomer == true) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF42312E),
                                    borderRadius: BorderRadius.circular(6),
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
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFD8C4BC),
                                    ),
                                  ),
                                ),
                              ],
                              IconButton(
                                onPressed: () {
                                  sounds.playTap();
                                  setState(() => _showEditLocalModal = true);
                                },
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // Actual Registered Name
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 4,
                            children: [
                              const Text(
                                'Actual Name:',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              Text(
                                _contactState.actualName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textBright,
                                ),
                              ),
                            ],
                          ),

                          if (_contactState.bio.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              _contactState.bio,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.45,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () {
                                  sounds.playTap();
                                  widget.onOpenChat(widget.contact.id);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accentPrimary,
                                  foregroundColor: AppColors.textBright,
                                  elevation: 1,
                                  minimumSize: const Size.fromHeight(44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  'Chat with $firstName',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Contact Details Section
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'CONTACT DETAILS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2D2321),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFF3D2E2B),
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.phone_outlined,
                                          size: 18,
                                          color: AppColors.accentLight,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'REGISTERED MOBILE NUMBER',
                                              style: TextStyle(
                                                fontSize: 10,
                                                letterSpacing: 0.6,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _contactState.phone.isNotEmpty
                                                  ? _contactState.phone
                                                  : 'Not provided',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                fontFamily: 'monospace',
                                                color: AppColors.textBright,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      InkWell(
                                        onTap: _handleCopyPhone,
                                        borderRadius: BorderRadius.circular(12),
                                        child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: _copiedPhone
                                              ? const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.check_rounded,
                                                      size: 16,
                                                      color:
                                                          AppColors.accentLight,
                                                    ),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      'Copied',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: AppColors
                                                            .accentLight,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : const Icon(
                                                  Icons.copy_rounded,
                                                  size: 16,
                                                  color: AppColors.textMuted,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color.fromRGBO(53, 40, 38, 0.50),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _contactState.isCustomer == true
                                              ? AppColors.accentPrimary
                                              : const Color(0xFF2D2321),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color:
                                                _contactState.isCustomer == true
                                                    ? const Color(0xFFA67E73)
                                                    : const Color(0xFF3D2E2B),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.verified_user_outlined,
                                          size: 20,
                                          color: _contactState.isCustomer == true
                                              ? Colors.white
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Do you want to add this contact as a Customer?',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textBright,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _contactState.isCustomer == true
                                                  ? 'Currently classified as an active Customer'
                                                  : 'Classify under your Customers filter tab',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      WarmToggleSwitch(
                                        value: _contactState.isCustomer == true,
                                        onChanged: (_) =>
                                            _handleToggleCustomer(),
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

                    // Chat Content & Archive Card
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'CHAT CONTENT & ARCHIVE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.borderWarm),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                ArchiveNavRow(
                                  icon: Icons.folder_outlined,
                                  title: 'Shared Media & Files',
                                  subtitle:
                                      'Photos given by you, them & documents',
                                  badgeText: '$totalMediaFilesCount items',
                                  onTap: () {
                                    sounds.playTap();
                                    setState(
                                      () => _activeView = _PersonInfoView.media,
                                    );
                                  },
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color.fromRGBO(53, 40, 38, 0.50),
                                ),
                                ArchiveNavRow(
                                  icon: Icons.star_rounded,
                                  title: 'Star Messages',
                                  subtitle: 'Saved tips and important reminders',
                                  badgeText:
                                      '${contactStarredMessages.length} starred',
                                  onTap: () {
                                    sounds.playTap();
                                    setState(
                                      () =>
                                          _activeView = _PersonInfoView.starred,
                                    );
                                  },
                                ),
                                const Divider(
                                  height: 1,
                                  color: Color.fromRGBO(53, 40, 38, 0.50),
                                ),
                                ArchiveNavRow(
                                  icon: Icons.timer_outlined,
                                  title: 'Disappearing Messages',
                                  subtitle: disappearing?.enabled == true
                                      ? 'Active timeframe: ${disappearing!.label}'
                                      : 'Off · Messages remain in chat',
                                  badgeText: disappearing?.enabled == true
                                      ? 'ON (${disappearing!.label})'
                                      : 'OFF',
                                  badgeHighlighted:
                                      disappearing?.enabled == true,
                                  onTap: () {
                                    sounds.playTap();
                                    setState(
                                      () => _showDisappearingModal = true,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Customer Reports Section
                    if (_contactState.isCustomer == true ||
                        _submittedReports.isNotEmpty)
                      PersonInfoReportsSection(
                        firstName: firstName,
                        submittedReports: _submittedReports,
                        onOpenAssignModal: () =>
                            setState(() => _showAssignModal = true),
                        onOpenPdf: widget.onOpenPdf,
                        onOpenImage: widget.onOpenImage,
                      ),

                    // Block & Privacy Section
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: _contactState.isBlocked
                                        ? const Color.fromRGBO(69, 10, 10, 0.60)
                                        : const Color(0xFF2D2321),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _contactState.isBlocked
                                          ? const Color.fromRGBO(
                                              127,
                                              29,
                                              29,
                                              0.40,
                                            )
                                          : const Color(0xFF3D2E2B),
                                    ),
                                  ),
                                  child: Icon(
                                    _contactState.isBlocked
                                        ? Icons.shield_outlined
                                        : Icons.verified_user_outlined,
                                    size: 18,
                                    color: _contactState.isBlocked
                                        ? const Color(0xFFFCA5A5)
                                        : AppColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _contactState.isBlocked
                                            ? 'Contact Blocked'
                                            : 'Block Contact',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textBright,
                                        ),
                                      ),
                                      Text(
                                        _contactState.isBlocked
                                            ? 'This person cannot send messages or view updates.'
                                            : 'Prevent messages or notifications from this person.',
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
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _handleToggleBlock,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _contactState.isBlocked
                                    ? AppColors.cardSurface
                                    : const Color.fromRGBO(69, 10, 10, 0.40),
                                foregroundColor: _contactState.isBlocked
                                    ? AppColors.textBright
                                    : const Color(0xFFFCA5A5),
                                elevation: 0,
                                minimumSize: const Size.fromHeight(42),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: _contactState.isBlocked
                                        ? const Color(0xFF523B36)
                                        : const Color.fromRGBO(
                                            127,
                                            29,
                                            29,
                                            0.40,
                                          ),
                                  ),
                                ),
                              ),
                              child: Text(
                                _contactState.isBlocked
                                    ? 'Unblock Contact'
                                    : 'Block This Person',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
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
            ],
          ),

          // Modal: Edit Local Contact
          if (_showEditLocalModal)
            EditLocalContactModal(
              contact: _contactState,
              initials: initials,
              onClose: () => setState(() => _showEditLocalModal = false),
              onSave: _handleSaveLocalContact,
            ),

          // Modal: Disappearing Messages
          if (_showDisappearingModal)
            DisappearingMessagesModal(
              contact: _contactState,
              onClose: () => setState(() => _showDisappearingModal = false),
              onUpdated: _syncFromBackend,
            ),

          // Modal: Fullscreen Profile Picture Preview
          if (_showDpPreview)
            ProfilePictureModal(
              data: ProfileAvatarPreviewData(
                avatarUrl: _contactState.avatar,
                name: _contactState.savedName,
                subtitle: _contactState.phone.isNotEmpty
                    ? _contactState.phone
                    : _contactState.actualName,
              ),
              onClose: () => setState(() => _showDpPreview = false),
            ),

          // Modal: Assign Report
          if (_showAssignModal)
            AssignReportModal(
              contact: _contactState,
              firstName: firstName,
              onClose: () => setState(() => _showAssignModal = false),
            ),
        ],
      ),
    );
  }
}

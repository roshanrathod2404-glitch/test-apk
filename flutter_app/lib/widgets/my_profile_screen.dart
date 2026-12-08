import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

/// User profile & credentials editor matching src/components/MyProfileScreen.tsx.
class MyProfileScreen extends StatefulWidget {
  final VoidCallback onBack;

  const MyProfileScreen({
    super.key,
    required this.onBack,
  });

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _goalCtrl;
  late String _email;
  late String _avatar;
  late String _countryFlag;
  late String _country;
  late String _language;

  bool _isSaved = false;
  bool _isUploadingAvatar = false;
  String? _profileError;
  Timer? _savedTimer;

  @override
  void initState() {
    super.initState();
    final current = backendService.getUser();
    _nameCtrl = TextEditingController(text: current.name);
    _phoneCtrl = TextEditingController(text: current.phone);
    _bioCtrl = TextEditingController(text: current.bio);
    _goalCtrl = TextEditingController(text: current.wellnessGoal);
    _email = current.email;
    _avatar = current.avatar;
    _countryFlag = (current.countryFlag != null && current.countryFlag!.isNotEmpty)
        ? current.countryFlag!
        : '🇺🇸';
    _country = (current.country != null && current.country!.isNotEmpty)
        ? current.country!
        : 'United States';
    _language = (current.language != null && current.language!.isNotEmpty)
        ? current.language!
        : 'English';
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _bioCtrl.dispose();
    _goalCtrl.dispose();
    super.dispose();
  }

  ImageProvider? _resolveAvatarProvider(String rawUrl) {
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

  String _initialsFor(String rawName) {
    final parts = rawName
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .toList();
    if (parts.isEmpty) return 'SF';
    return parts.map((p) => p[0].toUpperCase()).join();
  }

  void _handleSave() {
    try {
      setState(() => _profileError = null);
      sounds.playChime();
      final trimmedName = _nameCtrl.text.trim();
      backendService.updateUser(
        name: trimmedName.isNotEmpty ? trimmedName : 'SmartFit User',
        phone: _phoneCtrl.text.trim(),
        avatar: _avatar,
        bio: _bioCtrl.text.trim(),
        wellnessGoal: _goalCtrl.text.trim(),
      );
      setState(() => _isSaved = true);
      _savedTimer?.cancel();
      _savedTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted) {
          setState(() => _isSaved = false);
        }
      });
    } catch (err) {
      setState(() {
        _profileError = err.toString().isNotEmpty
            ? err.toString()
            : 'Unable to save profile right now.';
      });
    }
  }

  Future<void> _handleAvatarUpload() async {
    if (_isUploadingAvatar) return;
    setState(() => _isUploadingAvatar = true);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 420,
        maxHeight: 420,
        imageQuality: 72,
      );
      if (picked == null) return;

      final Uint8List bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : 'jpg';
      final rawMime = picked.mimeType ??
          (ext == 'png'
              ? 'image/png'
              : ext == 'webp'
                  ? 'image/webp'
                  : 'image/jpeg');

      final validation = validateUploadFile(
        fileName: picked.name,
        sizeBytes: bytes.length,
        mimeType: rawMime,
        kind: UploadFileKind.image,
      );
      if (!validation.valid) {
        if (!mounted) return;
        setState(
          () => _profileError = validation.reason ?? 'Unsupported image file.',
        );
        return;
      }

      if (!verifyFileSignatureBytes(
        bytes,
        ExpectedSignatureCategory.image,
        mimeType: rawMime,
      )) {
        if (!mounted) return;
        setState(
          () => _profileError =
              'Image content does not match an allowed image format.',
        );
        return;
      }

      final normalizedMime =
          (rawMime == 'image/png' || rawMime == 'image/webp')
              ? rawMime
              : 'image/jpeg';
      final dataUrl = 'data:$normalizedMime;base64,${base64Encode(bytes)}';
      sounds.playTap();
      if (!mounted) return;
      setState(() {
        _profileError = null;
        _avatar = dataUrl;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _profileError = 'Unable to pick image.');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
      }
    }
  }

  void _handleRemovePhoto() {
    sounds.playTap();
    setState(() => _avatar = '');
  }

  @override
  Widget build(BuildContext context) {
    final avatarProvider = _resolveAvatarProvider(_avatar);
    final displayName = _nameCtrl.text.trim();
    final initials = _initialsFor(displayName);
    final bioText = _bioCtrl.text.trim();

    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: Column(
        children: [
          // Sticky Header
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: const BoxDecoration(
              color: Color.fromRGBO(30, 23, 22, 0.85),
              border: Border(
                bottom: BorderSide(color: Color.fromRGBO(255, 255, 255, 0.10)),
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
                        color: AppColors.textBright,
                      ),
                      tooltip: 'Back',
                    ),
                    const Text(
                      'Edit Profile',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: AppColors.textBright,
                      ),
                    ),
                    InkWell(
                      onTap: _handleSave,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: _isSaved
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : const Text(
                                'Save',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textBright,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Scroll Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 512),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Profile Card & Avatar Editor
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: AppColors.cardElevDark,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF523B36),
                                      width: 2,
                                    ),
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
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: InkWell(
                                    onTap: _handleAvatarUpload,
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
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              displayName.isNotEmpty
                                  ? displayName
                                  : 'Your Display Name',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textBright,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Text(
                                bioText.isNotEmpty
                                    ? bioText
                                    : 'Add a personal status or wellness bio',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.only(top: 12),
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: Color.fromRGBO(53, 40, 38, 0.60),
                                  ),
                                ),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _handleAvatarUpload,
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 14,
                                      color: AppColors.accentLight,
                                    ),
                                    label: Text(
                                      _isUploadingAvatar
                                          ? 'Loading...'
                                          : 'Upload Photo',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textBright,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: AppColors.cardElevDark,
                                      side: const BorderSide(
                                        color: AppColors.borderWarm,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  if (_avatar.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: _handleRemovePhoto,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 14,
                                        color: Color(0xFFFCA5A5),
                                      ),
                                      label: const Text(
                                        'Remove',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: Color(0xFFFCA5A5),
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF241C1A),
                                        side: const BorderSide(
                                          color: Color.fromRGBO(
                                            127,
                                            29,
                                            29,
                                            0.40,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (_profileError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _profileError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFFCA5A5),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Basic Profile Details Section
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'BASIC PROFILE DETAILS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Display Name
                            const _FieldLabel(
                              icon: Icons.person_outline_rounded,
                              label: 'Display Name',
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _nameCtrl,
                              maxLength: 120,
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textBright,
                              ),
                              decoration: _fieldDecoration(
                                hintText: 'e.g. Your full name',
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Visible in chats, contacts, and wellness groups.',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: Color.fromRGBO(53, 40, 38, 0.40),
                              ),
                            ),

                            // Bio / Status
                            const _FieldLabel(
                              icon: Icons.edit_note_rounded,
                              label: 'Bio & Status',
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _bioCtrl,
                              maxLines: 2,
                              maxLength: 400,
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textBright,
                              ),
                              decoration: _fieldDecoration(
                                hintText:
                                    'Tell contacts about your wellness journey...',
                              ),
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: Color.fromRGBO(53, 40, 38, 0.40),
                              ),
                            ),

                            // Daily Wellness Target
                            const _FieldLabel(
                              icon: Icons.track_changes_rounded,
                              label: 'Daily Wellness Target',
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _goalCtrl,
                              maxLength: 200,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textBright,
                              ),
                              decoration: _fieldDecoration(
                                hintText:
                                    'e.g. Hydration 2.5L/day & 10,000 steps daily',
                              ),
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: Color.fromRGBO(53, 40, 38, 0.40),
                              ),
                            ),

                            // Region & Language
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const _FieldLabel(
                                  icon: Icons.language_rounded,
                                  label: 'Region & Language',
                                ),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.bgHeader,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFF352725),
                                      ),
                                    ),
                                    child: Text(
                                      '$_countryFlag $_country · $_language',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textBright,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Contact & Credentials Section
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'CONTACT & CREDENTIALS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _FieldLabel(
                              icon: Icons.mail_outline_rounded,
                              label: 'Email Address',
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF161110),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      const Color.fromRGBO(53, 39, 37, 0.70),
                                ),
                              ),
                              child: Text(
                                _email,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Managed by your signed-in Google Account.',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: Color.fromRGBO(53, 40, 38, 0.40),
                              ),
                            ),

                            const _FieldLabel(
                              icon: Icons.phone_outlined,
                              label: 'Phone Number',
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _phoneCtrl,
                              maxLength: 40,
                              keyboardType: TextInputType.phone,
                              style: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: AppColors.textBright,
                              ),
                              decoration: _fieldDecoration(
                                hintText: '+1 (555) 000-0000',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Bottom Save Button
                      ElevatedButton.icon(
                        onPressed: _handleSave,
                        icon: Icon(
                          _isSaved
                              ? Icons.check_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                          color: _isSaved ? Colors.white : AppColors.textBright,
                        ),
                        label: Text(
                          _isSaved
                              ? 'Profile Updated Successfully!'
                              : 'Save Profile Changes',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textBright,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: AppColors.textBright,
                          minimumSize: const Size.fromHeight(46),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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

  InputDecoration _fieldDecoration({required String hintText}) {
    return InputDecoration(
      counterText: '',
      filled: true,
      fillColor: AppColors.bgHeader,
      hintText: hintText,
      hintStyle: const TextStyle(
        fontSize: 12,
        color: Color.fromRGBO(168, 144, 134, 0.60),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF352725)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF352725)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accentPrimary),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FieldLabel({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.accentLight),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.accentLight,
          ),
        ),
      ],
    );
  }
}

import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'person_info_widgets.dart';

class EditLocalContactModal extends StatefulWidget {
  final Contact contact;
  final String initials;
  final VoidCallback onClose;
  final void Function({
    required String savedName,
    required String avatar,
    required bool isCustomer,
  }) onSave;

  const EditLocalContactModal({
    super.key,
    required this.contact,
    required this.initials,
    required this.onClose,
    required this.onSave,
  });

  @override
  State<EditLocalContactModal> createState() => _EditLocalContactModalState();
}

class _EditLocalContactModalState extends State<EditLocalContactModal> {
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _savedNameCtrl;
  late String _editAvatar;
  late bool _editIsCustomer;
  String? _avatarUploadError;

  @override
  void initState() {
    super.initState();
    _savedNameCtrl = TextEditingController(text: widget.contact.savedName);
    _editAvatar = widget.contact.avatar;
    _editIsCustomer = widget.contact.isCustomer == true;
  }

  @override
  void dispose() {
    _savedNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final result = await pickAndValidateContactAvatar(_imagePicker);
    if (!mounted || result.cancelled) return;
    if (result.error != null) {
      setState(() => _avatarUploadError = result.error);
      return;
    }
    if (result.dataUrl != null) {
      sounds.playTap();
      setState(() {
        _avatarUploadError = null;
        _editAvatar = result.dataUrl!;
      });
    }
  }

  void _handleSave() {
    final trimmed = _savedNameCtrl.text.trim();
    final nextSavedName =
        trimmed.isNotEmpty ? trimmed : widget.contact.actualName;
    widget.onSave(
      savedName: nextSavedName,
      avatar: _editAvatar,
      isCustomer: _editIsCustomer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewProvider =
        resolvePersonImageProvider(_editAvatar, MediaUrlContext.avatar);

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
                constraints: BoxConstraints(
                  maxWidth: 448,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.90,
                ),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.only(bottom: 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: AppColors.cardElevated),
                                ),
                                child: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Edit Local Contact',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Customized strictly on your device',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.accentLight,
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
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(
                                    color: Color.fromRGBO(56, 42, 40, 0.60),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Avatar Preview & Picker
                        Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.accentPrimary,
                                    width: 2,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                alignment: Alignment.center,
                                child: previewProvider != null
                                    ? Image(
                                        image: previewProvider,
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover,
                                      )
                                    : Text(
                                        widget.initials,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: InkWell(
                                  onTap: _pickAvatar,
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: AppColors.accentPrimary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.bgBase,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: _pickAvatar,
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.camera_alt_outlined,
                                    size: 12,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Upload Custom DP',
                                    style: TextStyle(
                                      fontSize: 11,
                                      decoration: TextDecoration.underline,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_editAvatar.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '·',
                                  style:
                                      TextStyle(color: AppColors.cardElevated),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  sounds.playTap();
                                  setState(() => _editAvatar = '');
                                },
                                child: const Text(
                                  'Remove Photo',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFFFCA5A5),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_avatarUploadError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _avatarUploadError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFFCA5A5),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Saved Contact Name Input
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'SAVED CONTACT NAME',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: AppColors.accentLight,
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                sounds.playTap();
                                _savedNameCtrl.text = widget.contact.actualName;
                              },
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.rotate_left_rounded,
                                    size: 12,
                                    color: AppColors.accentLight,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Use Actual Name',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _savedNameCtrl,
                          maxLength: 120,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: AppColors.cardSurface,
                            hintText: 'e.g. Display Name',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color.fromRGBO(96, 67, 61, 0.60),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Only you will see this custom saved name on this device.',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Actual Name Info Box
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A201F),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color.fromRGBO(96, 67, 61, 0.40),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Registered Actual Name:',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                widget.contact.actualName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Customer Switch Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2A201F),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color.fromRGBO(96, 67, 61, 0.60),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Do you want to add this contact as a Customer?',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Tagging as a Customer makes them appear under your Customers filter tab.',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              WarmToggleSwitch(
                                value: _editIsCustomer,
                                onChanged: (val) {
                                  sounds.playTap();
                                  setState(() => _editIsCustomer = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Actions
                        Container(
                          padding: const EdgeInsets.only(top: 12),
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
                                    backgroundColor: const Color(0xFF2A201F),
                                    foregroundColor: AppColors.accentLight,
                                    side: const BorderSide(
                                      color: Color.fromRGBO(96, 67, 61, 0.40),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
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
                                child: ElevatedButton.icon(
                                  onPressed: _handleSave,
                                  icon:
                                      const Icon(Icons.check_rounded, size: 14),
                                  label: const Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentPrimary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

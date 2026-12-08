import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import '../utils/wallpaper_styles.dart';

enum WallpaperPickerVariant {
  adminModal,
  standardModal,
  fullScreen,
}

/// Shared reusable wallpaper picker body used across [ChatWallpaperModal],
/// [StandardUserWallpaperModal], and [ChatWallpaperScreen].
class WallpaperPickerContent extends StatefulWidget {
  final ChatWallpaperConfig config;
  final ValueChanged<ChatWallpaperConfig> onConfigChanged;
  final WallpaperPickerVariant variant;

  const WallpaperPickerContent({
    super.key,
    required this.config,
    required this.onConfigChanged,
    required this.variant,
  });

  @override
  State<WallpaperPickerContent> createState() => _WallpaperPickerContentState();
}

class _WallpaperPickerContentState extends State<WallpaperPickerContent> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _searchCtrl = TextEditingController();

  WallpaperCategory _activeCategory = WallpaperCategory.all;
  String _searchQuery = '';
  String? _uploadError;
  bool _isUploading = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _selectedPresetId {
    final id = widget.config.presetId;
    return (id != null && id.isNotEmpty) ? id : 'botanical';
  }

  ImageProvider? _resolveImageProvider(String? rawUrl) {
    final safeUrl = sanitizeMediaUrl(rawUrl, MediaUrlContext.wallpaper);
    if (safeUrl.isEmpty) return null;
    if (safeUrl.startsWith('data:image/')) {
      final commaIdx = safeUrl.indexOf(',');
      if (commaIdx > 0) {
        try {
          final bytes = base64Decode(safeUrl.substring(commaIdx + 1));
          return MemoryImage(bytes);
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

  String _mimeFromPath(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> _handleFileUpload() async {
    if (_isUploading) return;
    setState(() => _isUploading = true);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 78,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final mime = picked.mimeType ?? _mimeFromPath(picked.name);
      final validation = validateUploadFile(
        fileName: picked.name,
        sizeBytes: bytes.length,
        mimeType: mime,
        kind: UploadFileKind.image,
      );
      if (!validation.valid) {
        if (!mounted) return;
        setState(
          () => _uploadError = validation.reason ?? 'Unsupported image file.',
        );
        return;
      }

      if (!verifyFileSignatureBytes(
        bytes,
        ExpectedSignatureCategory.image,
        mimeType: mime,
      )) {
        if (!mounted) return;
        setState(
          () => _uploadError =
              'Image content does not match an allowed image format.',
        );
        return;
      }

      final normalizedMime =
          (mime == 'image/png' || mime == 'image/webp' || mime == 'image/gif')
              ? mime
              : 'image/jpeg';
      final dataUrl = 'data:$normalizedMime;base64,${base64Encode(bytes)}';
      final safeUrl = sanitizeMediaUrl(dataUrl, MediaUrlContext.wallpaper);
      if (safeUrl.isEmpty) {
        if (!mounted) return;
        setState(() => _uploadError = 'Unsupported image encoding.');
        return;
      }

      sounds.playTap();
      if (!mounted) return;
      setState(() => _uploadError = null);
      widget.onConfigChanged(
        widget.config.copyWith(
          type: WallpaperType.custom,
          customImageUrl: safeUrl,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _uploadError = 'Unable to load image from device.');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _handleSelectPreset(String presetId) {
    sounds.playTap();
    widget.onConfigChanged(
      widget.config.copyWith(
        type: WallpaperType.preset,
        presetId: presetId,
      ),
    );
  }

  void _handleClearCustomImage() {
    sounds.playTap();
    widget.onConfigChanged(
      widget.config.copyWith(
        type: WallpaperType.preset,
        clearCustomImageUrl: true,
      ),
    );
  }

  IconData _getCategoryIcon(WallpaperCategory category) {
    switch (category) {
      case WallpaperCategory.wellness:
        return Icons.favorite_border_rounded;
      case WallpaperCategory.geometric:
        return Icons.grid_view_rounded;
      case WallpaperCategory.fluid:
        return Icons.waves_rounded;
      case WallpaperCategory.gradients:
        return Icons.palette_outlined;
      case WallpaperCategory.all:
        return Icons.apps_rounded;
    }
  }

  int _getCategoryCount(WallpaperCategory cat) {
    if (cat == WallpaperCategory.all) return kWallpaperPresets.length;
    return kWallpaperPresets.where((p) => p.category == cat).length;
  }

  @override
  Widget build(BuildContext context) {
    final isFullScreen = widget.variant == WallpaperPickerVariant.fullScreen;
    final isStandardModal =
        widget.variant == WallpaperPickerVariant.standardModal;

    final cfg = widget.config.copyWith(presetId: _selectedPresetId);
    final customProvider = _resolveImageProvider(cfg.customImageUrl);

    final queryLower = _searchQuery.trim().toLowerCase();
    final filteredPresets = kWallpaperPresets.where((preset) {
      final matchesCategory = _activeCategory == WallpaperCategory.all ||
          preset.category == _activeCategory;
      final matchesSearch = !isFullScreen ||
          queryLower.isEmpty ||
          preset.name.toLowerCase().contains(queryLower) ||
          preset.subtitle.toLowerCase().contains(queryLower);
      return matchesCategory && matchesSearch;
    }).toList();

    final selectedPresetName = resolveWallpaperPreset(_selectedPresetId).name;
    final activeWallpaperLabel = cfg.type == WallpaperType.custom
        ? (isFullScreen ? 'Custom Upload' : 'Custom Photo')
        : selectedPresetName;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isFullScreen) ...[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 14,
                      color: AppColors.accentLight,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'LIVE CHAT PREVIEW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Real-time interactive preview',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],

        // Live Preview Card
        _buildPreviewCard(
          cfg: cfg,
          customProvider: customProvider,
          activeWallpaperLabel: activeWallpaperLabel,
          isFullScreen: isFullScreen,
          isStandardModal: isStandardModal,
        ),
        SizedBox(height: isFullScreen ? 24 : (isStandardModal ? 16 : 12)),

        // Readability & Contrast Controls (placed first in full screen)
        if (isFullScreen) ...[
          _buildContrastCard(
            context: context,
            cfg: cfg,
            isFullScreen: true,
            isStandardModal: false,
          ),
          const SizedBox(height: 20),
        ],

        // Custom Upload Card
        _buildCustomUploadCard(
          cfg: cfg,
          customProvider: customProvider,
          isFullScreen: isFullScreen,
          isStandardModal: isStandardModal,
        ),
        SizedBox(height: isFullScreen ? 24 : (isStandardModal ? 16 : 12)),

        // Dim Level Slider (placed after upload card in modals)
        if (!isFullScreen) ...[
          _buildContrastCard(
            context: context,
            cfg: cfg,
            isFullScreen: false,
            isStandardModal: isStandardModal,
          ),
          SizedBox(height: isStandardModal ? 16 : 12),
        ],

        // Collection Header
        _buildCollectionHeader(
          filteredCount: filteredPresets.length,
          isFullScreen: isFullScreen,
          isStandardModal: isStandardModal,
        ),
        SizedBox(height: isFullScreen ? 12 : (isStandardModal ? 10 : 8)),

        // Search Bar (full screen only)
        if (isFullScreen) ...[
          _buildSearchField(),
          const SizedBox(height: 12),
        ],

        // Category Tabs
        _buildCategoryTabs(
          isFullScreen: isFullScreen,
          isStandardModal: isStandardModal,
        ),
        SizedBox(height: isFullScreen ? 14 : (isStandardModal ? 12 : 8)),

        // Presets Grid or Empty State
        _buildPresetGrid(
          cfg: cfg,
          filteredPresets: filteredPresets,
          isFullScreen: isFullScreen,
          isStandardModal: isStandardModal,
        ),
      ],
    );
  }

  Widget _buildPreviewCard({
    required ChatWallpaperConfig cfg,
    required ImageProvider? customProvider,
    required String activeWallpaperLabel,
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    if (isFullScreen) {
      return Container(
        height: 224,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color.fromRGBO(96, 67, 61, 0.60),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.35),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: ChatWallpaperBackground(
          wallpaper: cfg,
          customImageProvider: customProvider,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(33, 27, 26, 0.85),
                  border: Border(
                    bottom: BorderSide(
                      color: Color.fromRGBO(56, 42, 40, 0.80),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: AppColors.accentPrimary,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'MP',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Member Preview',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              height: 1.1,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Active now · 24h timer',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(56, 42, 40, 0.80),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color.fromRGBO(96, 67, 61, 0.40),
                        ),
                      ),
                      child: Text(
                        activeWallpaperLabel,
                        style: const TextStyle(
                          fontSize: 9,
                          fontFamily: 'monospace',
                          color: AppColors.accentLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(56, 42, 40, 0.95),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(4),
                                  topRight: Radius.circular(16),
                                  bottomLeft: Radius.circular(16),
                                  bottomRight: Radius.circular(16),
                                ),
                                border: Border.all(
                                  color:
                                      const Color.fromRGBO(96, 67, 61, 0.60),
                                ),
                              ),
                              child: const Text(
                                'Morning! ☀️ Hydration target set to 2.5L. Ready for the trail?',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Text(
                                '8:15 AM',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.accentPrimary,
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(16),
                                  topRight: Radius.circular(4),
                                  bottomLeft: Radius.circular(16),
                                  bottomRight: Radius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'Packed my water bottle and running shoes! Let us do this! 🏃‍♂️',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Text(
                                '8:16 AM · Read',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppColors.accentLight,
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(33, 27, 26, 0.90),
                  border: Border(
                    top: BorderSide(
                      color: Color.fromRGBO(56, 42, 40, 0.80),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color.fromRGBO(56, 42, 40, 0.80),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color.fromRGBO(96, 67, 61, 0.40),
                          ),
                        ),
                        child: const Text(
                          'Type a message...',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        color: AppColors.accentPrimary,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.send_rounded,
                        size: 12,
                        color: AppColors.textPrimary,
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

    return Container(
      height: isStandardModal ? 150 : 144,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color.fromRGBO(96, 67, 61, 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ChatWallpaperBackground(
        wallpaper: cfg,
        customImageProvider: customProvider,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: const BoxDecoration(
                color: Color.fromRGBO(33, 27, 26, 0.85),
                border: Border(
                  bottom: BorderSide(
                    color: Color.fromRGBO(56, 42, 40, 0.8),
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isStandardModal ? 'Live Preview' : 'Instant Chat Preview',
                    style: TextStyle(
                      fontSize: isStandardModal ? 11 : 10,
                      color: AppColors.accentLight,
                    ),
                  ),
                  Flexible(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isStandardModal ? 8 : 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(145, 107, 96, 0.7),
                        borderRadius: BorderRadius.circular(
                          isStandardModal ? 6 : 4,
                        ),
                      ),
                      child: Text(
                        activeWallpaperLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isStandardModal ? 11 : 9,
                          fontFamily: isStandardModal ? null : 'monospace',
                          fontWeight: isStandardModal
                              ? FontWeight.w500
                              : FontWeight.w400,
                          color: isStandardModal
                              ? AppColors.textBright
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isStandardModal ? 12 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      padding: EdgeInsets.symmetric(
                        horizontal: isStandardModal ? 12 : 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isStandardModal
                            ? const Color.fromRGBO(38, 30, 28, 0.95)
                            : const Color.fromRGBO(56, 42, 40, 0.95),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isStandardModal
                            ? 'Keep up the great hydration pace!'
                            : 'Keep up the great hydration pace! 💧',
                        style: TextStyle(
                          fontSize: isStandardModal ? 12 : 11,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: isStandardModal ? 8 : 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      padding: EdgeInsets.symmetric(
                        horizontal: isStandardModal ? 12 : 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isStandardModal
                            ? const Color(0xFF553C37)
                            : AppColors.accentPrimary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isStandardModal
                            ? 'Morning walk done! Feeling energized.'
                            : 'Morning run completed! Feeling energized. 🏃‍♂️',
                        style: TextStyle(
                          fontSize: isStandardModal ? 12 : 11,
                          fontWeight: FontWeight.w500,
                          color: isStandardModal
                              ? AppColors.textBright
                              : Colors.white,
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
    );
  }

  Widget _buildCustomUploadCard({
    required ChatWallpaperConfig cfg,
    required ImageProvider? customProvider,
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    final cardColor = isStandardModal
        ? const Color(0xFF2A201F)
        : AppColors.cardSurface;
    final cardRadius = isFullScreen ? 24.0 : 16.0;
    final borderColor = isStandardModal
        ? AppColors.borderWarm
        : const Color.fromRGBO(96, 67, 61, 0.60);

    return Container(
      padding: EdgeInsets.all(isFullScreen ? 16 : (isStandardModal ? 14 : 12)),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.upload_rounded,
                    size: isFullScreen ? 16 : 14,
                    color: AppColors.accentLight,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isFullScreen
                        ? 'Custom Image Wallpaper'
                        : (isStandardModal
                            ? 'Custom Photo'
                            : 'Custom Photo Upload'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isStandardModal
                          ? AppColors.textBright
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (cfg.type == WallpaperType.custom)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    (isFullScreen || isStandardModal) ? 'Active' : 'Selected',
                    style: TextStyle(
                      fontSize: (isFullScreen || isStandardModal) ? 10 : 9,
                      fontWeight: isStandardModal
                          ? FontWeight.w600
                          : FontWeight.w700,
                      color: isStandardModal
                          ? AppColors.textBright
                          : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          if (isFullScreen) ...[
            const SizedBox(height: 6),
            const Text(
              'Upload personal photos or custom graphics to set as your wallpaper.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),
          ] else
            SizedBox(height: isStandardModal ? 10 : 8),
          Row(
            children: [
              Expanded(
                child: isStandardModal
                    ? InkWell(
                        onTap: _handleFileUpload,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 42),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  const Color.fromRGBO(193, 160, 148, 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.image_outlined,
                                size: 16,
                                color: AppColors.accentLight,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isUploading
                                    ? 'Loading Photo...'
                                    : (cfg.customImageUrl != null
                                        ? 'Choose Another Photo'
                                        : 'Upload from Device'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textBright,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: _handleFileUpload,
                        icon: Icon(
                          Icons.image_outlined,
                          size: isFullScreen ? 16 : 14,
                        ),
                        label: Text(
                          _isUploading
                              ? 'Loading Photo...'
                              : (cfg.customImageUrl != null
                                  ? (isFullScreen
                                      ? 'Change Custom Photo'
                                      : 'Choose Another Photo')
                                  : (isFullScreen
                                      ? 'Upload Image from Device'
                                      : 'Upload from Device')),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isFullScreen
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.cardElevated,
                          foregroundColor: AppColors.textPrimary,
                          minimumSize: isFullScreen
                              ? const Size.fromHeight(42)
                              : null,
                          elevation: 1,
                          padding: isFullScreen
                              ? null
                              : const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 12,
                                ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              isFullScreen ? 16 : 12,
                            ),
                          ),
                        ),
                      ),
              ),
              if (cfg.customImageUrl != null) ...[
                SizedBox(width: isFullScreen ? 10 : 8),
                InkWell(
                  onTap: _handleClearCustomImage,
                  borderRadius: BorderRadius.circular(
                    isFullScreen ? 16 : 12,
                  ),
                  child: Container(
                    width: (isFullScreen || isStandardModal) ? 42 : null,
                    height: (isFullScreen || isStandardModal) ? 42 : null,
                    padding: (isFullScreen || isStandardModal)
                        ? null
                        : const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(
                        isFullScreen ? 16 : 12,
                      ),
                      border: Border.all(
                        color: const Color.fromRGBO(127, 29, 29, 0.40),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: Color(0xFFFCA5A5),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_uploadError != null) ...[
            SizedBox(height: (isFullScreen || isStandardModal) ? 8 : 6),
            Text(
              _uploadError!,
              style: TextStyle(
                fontSize: 11,
                color: isFullScreen
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFE3A06B),
              ),
            ),
          ],
          if (isFullScreen &&
              cfg.customImageUrl != null &&
              customProvider != null) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: () {
                sounds.playTap();
                widget.onConfigChanged(
                  cfg.copyWith(type: WallpaperType.custom),
                );
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cfg.type == WallpaperType.custom
                      ? AppColors.bgBase
                      : const Color.fromRGBO(33, 27, 26, 0.50),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: cfg.type == WallpaperType.custom
                        ? AppColors.accentPrimary
                        : const Color.fromRGBO(96, 67, 61, 0.40),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardElevated),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image(
                        image: customProvider,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Custom Uploaded Photo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            cfg.type == WallpaperType.custom
                                ? 'Selected as active background'
                                : 'Tap to select',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (cfg.type == WallpaperType.custom)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: AppColors.accentLight,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContrastCard({
    required BuildContext context,
    required ChatWallpaperConfig cfg,
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    final cardColor = isStandardModal
        ? const Color(0xFF2A201F)
        : AppColors.cardSurface;
    final cardRadius = isFullScreen ? 24.0 : 16.0;
    final borderColor = isStandardModal
        ? AppColors.borderWarm
        : const Color.fromRGBO(96, 67, 61, 0.60);

    return Container(
      padding: EdgeInsets.all(isFullScreen ? 16 : (isStandardModal ? 14 : 12)),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: isFullScreen ? 16 : 14,
                    color: AppColors.accentLight,
                  ),
                  SizedBox(width: (isFullScreen || isStandardModal) ? 6 : 4),
                  Text(
                    isFullScreen
                        ? 'Background Contrast & Dim'
                        : 'Text Contrast Dimming',
                    style: TextStyle(
                      fontSize: (isFullScreen || isStandardModal) ? 12 : 11,
                      fontWeight: FontWeight.w600,
                      color: isFullScreen
                          ? AppColors.textPrimary
                          : AppColors.accentLight,
                    ),
                  ),
                ],
              ),
              Text(
                isFullScreen
                    ? '${cfg.dimLevel.round()}% Darkness'
                    : '${cfg.dimLevel.round()}%',
                style: TextStyle(
                  fontSize: (isFullScreen || isStandardModal) ? 12 : 11,
                  fontFamily: 'monospace',
                  color: isStandardModal
                      ? AppColors.textBright
                      : (isFullScreen
                          ? AppColors.accentLight
                          : AppColors.textPrimary),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: (isFullScreen || isStandardModal) ? 5 : 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: isFullScreen || isStandardModal
                  ? const RoundSliderOverlayShape(overlayRadius: 20)
                  : const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: AppColors.accentPrimary,
              inactiveTrackColor: AppColors.bgBase,
              thumbColor: AppColors.accentPrimary,
            ),
            child: Slider(
              min: 0,
              max: 80,
              divisions: 16,
              value: cfg.dimLevel.clamp(0, 80),
              onChanged: (v) =>
                  widget.onConfigChanged(cfg.copyWith(dimLevel: v)),
            ),
          ),
          if (isFullScreen)
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Color.fromRGBO(96, 67, 61, 0.30),
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Soft Blur Filter',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.accentLight,
                    ),
                  ),
                  Row(
                    children: [0.0, 2.0, 4.0, 8.0].map((b) {
                      final isActive = cfg.blur == b;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: InkWell(
                          onTap: () {
                            sounds.playTap();
                            widget.onConfigChanged(cfg.copyWith(blur: b));
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppColors.accentPrimary
                                  : AppColors.bgBase,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              b == 0 ? 'None' : '${b.round()}px',
                              style: TextStyle(
                                fontSize: 10,
                                fontFamily: 'monospace',
                                fontWeight: isActive
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: isActive
                                    ? Colors.white
                                    : AppColors.accentLight,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCollectionHeader({
    required int filteredCount,
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              Icons.style_outlined,
              size: (isFullScreen || isStandardModal) ? 14 : 12,
              color: AppColors.accentLight,
            ),
            SizedBox(width: (isFullScreen || isStandardModal) ? 6 : 4),
            Text(
              isFullScreen
                  ? 'EARTH-TONED PRESETS COLLECTION'
                  : (isStandardModal
                      ? 'Themes & Presets'
                      : 'EARTH-TONED PRESETS (${kWallpaperPresets.length})'),
              style: TextStyle(
                fontSize: isStandardModal ? 12 : 11,
                fontWeight: FontWeight.w600,
                color: AppColors.accentLight,
                letterSpacing: isStandardModal
                    ? null
                    : (isFullScreen ? 0.6 : 0.5),
              ),
            ),
          ],
        ),
        Text(
          isFullScreen
              ? '$filteredCount of ${kWallpaperPresets.length} designs'
              : (isStandardModal
                  ? '$filteredCount designs'
                  : '$filteredCount shown'),
          style: TextStyle(
            fontSize: isStandardModal ? 11 : 10,
            fontFamily: isFullScreen ? 'monospace' : null,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );

    if (isFullScreen) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: row,
      );
    }
    return row;
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      maxLength: 80,
      onChanged: (v) => setState(() => _searchQuery = v),
      style: const TextStyle(
        fontSize: 12,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: AppColors.cardSurface,
        hintText: 'Search motifs, gradients, or patterns...',
        hintStyle: const TextStyle(
          fontSize: 12,
          color: AppColors.textMuted,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 18,
          color: AppColors.accentLight,
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? TextButton(
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
                child: const Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.accentLight,
                  ),
                ),
              )
            : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Color.fromRGBO(96, 67, 61, 0.60),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Color.fromRGBO(96, 67, 61, 0.60),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.accentPrimary),
        ),
      ),
    );
  }

  Widget _buildCategoryTabs({
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    final height = isFullScreen ? 40.0 : (isStandardModal ? 38.0 : 34.0);
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kWallpaperCategories.length,
        separatorBuilder: (_, __) =>
            SizedBox(width: (isFullScreen || isStandardModal) ? 8 : 6),
        itemBuilder: (context, idx) {
          final cat = kWallpaperCategories[idx];
          final active = _activeCategory == cat;
          final count = _getCategoryCount(cat);
          return InkWell(
            onTap: () {
              sounds.playTap();
              setState(() => _activeCategory = cat);
            },
            borderRadius: BorderRadius.circular(
              (isFullScreen || isStandardModal) ? 12 : 8,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: EdgeInsets.symmetric(
                horizontal: isStandardModal ? 14 : (isFullScreen ? 12 : 10),
                vertical: (isFullScreen || isStandardModal) ? 8 : 6,
              ),
              decoration: BoxDecoration(
                color: active
                    ? AppColors.accentPrimary
                    : (isStandardModal
                        ? const Color(0xFF2A201F)
                        : AppColors.cardSurface),
                borderRadius: BorderRadius.circular(
                  (isFullScreen || isStandardModal) ? 12 : 8,
                ),
                border: Border.all(
                  color: active
                      ? AppColors.accentLight
                      : (isStandardModal
                          ? AppColors.borderWarm
                          : (isFullScreen
                              ? const Color.fromRGBO(96, 67, 61, 0.50)
                              : const Color.fromRGBO(96, 67, 61, 0.40))),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _getCategoryIcon(cat),
                    size: (isFullScreen || isStandardModal) ? 14 : 12,
                    color: active
                        ? (isStandardModal ? AppColors.textBright : Colors.white)
                        : AppColors.accentLight,
                  ),
                  SizedBox(width: (isFullScreen || isStandardModal) ? 6 : 4),
                  Text(
                    cat.label,
                    style: TextStyle(
                      fontSize: (isFullScreen || isStandardModal) ? 12 : 11,
                      fontWeight: isFullScreen
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: active
                          ? (isStandardModal
                              ? AppColors.textBright
                              : Colors.white)
                          : AppColors.accentLight,
                    ),
                  ),
                  if (isFullScreen) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color.fromRGBO(0, 0, 0, 0.25)
                            : AppColors.bgBase,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 10,
                          fontFamily: 'monospace',
                          color: active ? Colors.white : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPresetGrid({
    required ChatWallpaperConfig cfg,
    required List<WallpaperPresetOption> filteredPresets,
    required bool isFullScreen,
    required bool isStandardModal,
  }) {
    if (isFullScreen && filteredPresets.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: const Color.fromRGBO(56, 42, 40, 0.40),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.cardElevated),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.wallpaper_outlined,
              size: 32,
              color: AppColors.accentPrimary,
            ),
            SizedBox(height: 8),
            Text(
              'No matching designs found',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Try searching another keyword or switch category tab.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    final grid = GridView.builder(
      shrinkWrap: true,
      physics: isStandardModal
          ? const NeverScrollableScrollPhysics()
          : null,
      itemCount: filteredPresets.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: isFullScreen ? 12 : (isStandardModal ? 10 : 8),
        mainAxisSpacing: isFullScreen ? 12 : (isStandardModal ? 10 : 8),
        mainAxisExtent: isFullScreen ? 128 : (isStandardModal ? 104 : 80),
      ),
      itemBuilder: (context, idx) {
        final preset = filteredPresets[idx];
        final isSelected = cfg.type == WallpaperType.preset &&
            _selectedPresetId == preset.id;
        return WallpaperPresetTile(
          preset: preset,
          isSelected: isSelected,
          variant: widget.variant,
          onTap: () => _handleSelectPreset(preset.id),
        );
      },
    );

    if (isStandardModal) {
      return grid;
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: isFullScreen ? 480 : 260),
      child: grid,
    );
  }
}

/// Reusable preset preview card rendered inside the 2-column preset grid.
class WallpaperPresetTile extends StatelessWidget {
  final WallpaperPresetOption preset;
  final bool isSelected;
  final WallpaperPickerVariant variant;
  final VoidCallback onTap;

  const WallpaperPresetTile({
    super.key,
    required this.preset,
    required this.isSelected,
    required this.variant,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isFullScreen = variant == WallpaperPickerVariant.fullScreen;
    final isStandardModal = variant == WallpaperPickerVariant.standardModal;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            (isFullScreen || isStandardModal) ? 16 : 12,
          ),
          border: Border.all(
            color: isSelected
                ? AppColors.accentLight
                : (isStandardModal
                    ? AppColors.borderWarm
                    : (isFullScreen
                        ? const Color.fromRGBO(96, 67, 61, 0.60)
                        : const Color.fromRGBO(96, 67, 61, 0.50))),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: isFullScreen
                        ? const Color.fromRGBO(145, 107, 96, 0.55)
                        : (isStandardModal
                            ? const Color.fromRGBO(145, 107, 96, 0.45)
                            : const Color.fromRGBO(145, 107, 96, 0.40)),
                    blurRadius: isFullScreen ? 10 : (isStandardModal ? 8 : 6),
                    spreadRadius: 1,
                  ),
                ]
              : (isFullScreen
                  ? const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.25),
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ]
                  : null),
        ),
        clipBehavior: Clip.antiAlias,
        child: ChatWallpaperBackground(
          wallpaper: ChatWallpaperConfig(
            type: WallpaperType.preset,
            presetId: preset.id,
            dimLevel: 15,
            blur: 0,
          ),
          child: Container(
            color: const Color.fromRGBO(0, 0, 0, 0.15),
            padding: EdgeInsets.all(
              (isFullScreen || isStandardModal) ? 10 : 8,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (preset.badge != null)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal:
                              (isFullScreen || isStandardModal) ? 8 : 6,
                          vertical:
                              (isFullScreen || isStandardModal) ? 2 : 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isStandardModal
                              ? preset.badge!
                              : preset.badge!.toUpperCase(),
                          style: TextStyle(
                            fontSize:
                                isStandardModal ? 10 : (isFullScreen ? 9 : 8),
                            fontWeight: isStandardModal
                                ? FontWeight.w600
                                : FontWeight.w700,
                            letterSpacing: isStandardModal
                                ? null
                                : (isFullScreen ? 0.6 : 0.4),
                            color: isStandardModal
                                ? AppColors.textBright
                                : Colors.white,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    if (isSelected)
                      Container(
                        width: (isFullScreen || isStandardModal) ? 20 : 16,
                        height: (isFullScreen || isStandardModal) ? 20 : 16,
                        decoration: const BoxDecoration(
                          color: AppColors.accentPrimary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.check_rounded,
                          size: isFullScreen ? 13 : (isStandardModal ? 12 : 10),
                          color: isStandardModal
                              ? AppColors.textBright
                              : Colors.white,
                        ),
                      ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: (isFullScreen || isStandardModal) ? 8 : 6,
                    vertical: (isFullScreen || isStandardModal) ? 6 : 3,
                  ),
                  decoration: BoxDecoration(
                    color: isStandardModal
                        ? const Color.fromRGBO(30, 23, 22, 0.90)
                        : const Color.fromRGBO(33, 27, 26, 0.85),
                    borderRadius: BorderRadius.circular(
                      (isFullScreen || isStandardModal) ? 12 : 8,
                    ),
                    border: Border.all(
                      color: isStandardModal
                          ? const Color.fromRGBO(255, 255, 255, 0.10)
                          : (isFullScreen
                              ? const Color.fromRGBO(96, 67, 61, 0.40)
                              : const Color.fromRGBO(96, 67, 61, 0.30)),
                    ),
                  ),
                  child: isFullScreen
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              preset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              preset.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 9,
                                color: AppColors.accentLight,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          preset.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isStandardModal ? 12 : 11,
                            fontWeight: isStandardModal
                                ? FontWeight.w600
                                : FontWeight.w700,
                            color: isStandardModal
                                ? AppColors.textBright
                                : AppColors.textPrimary,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

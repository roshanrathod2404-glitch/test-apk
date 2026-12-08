import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'wallpaper_picker_content.dart';

/// Admin chat wallpaper & theme selector with live chat preview, custom image upload,
/// dim/blur controls, category filter, and preset search.
class ChatWallpaperScreen extends StatefulWidget {
  final VoidCallback onBack;

  const ChatWallpaperScreen({
    super.key,
    required this.onBack,
  });

  @override
  State<ChatWallpaperScreen> createState() => _ChatWallpaperScreenState();
}

class _ChatWallpaperScreenState extends State<ChatWallpaperScreen> {
  late ChatWallpaperConfig _config;
  bool _isSaved = false;
  Timer? _savedTimer;

  @override
  void initState() {
    super.initState();
    final current = backendService.getChatWallpaper();
    final normalizedPreset =
        (current.presetId != null && current.presetId!.isNotEmpty)
            ? current.presetId!
            : 'botanical';
    _config = current.copyWith(presetId: normalizedPreset);
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
    super.dispose();
  }

  void _triggerSavedBanner() {
    setState(() => _isSaved = true);
    _savedTimer?.cancel();
    _savedTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() => _isSaved = false);
      }
    });
  }

  void _handleSave() {
    sounds.playChime();
    backendService.setChatWallpaper(
      type: _config.type,
      presetId: _config.presetId ?? 'botanical',
      customImageUrl: _config.customImageUrl,
      clearCustomImageUrl: _config.customImageUrl == null,
      dimLevel: _config.dimLevel,
      blur: _config.blur,
    );
    _triggerSavedBanner();
  }

  void _handleReset() {
    sounds.playTap();
    setState(() {
      _config = const ChatWallpaperConfig(
        type: WallpaperType.preset,
        presetId: 'botanical',
        dimLevel: 35,
        blur: 0,
      );
    });
    backendService.setChatWallpaper(
      type: WallpaperType.preset,
      presetId: 'botanical',
      clearCustomImageUrl: true,
      dimLevel: 35,
      blur: 0,
    );
    _triggerSavedBanner();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Column(
        children: [
          // Sticky Header
          Container(
            decoration: const BoxDecoration(
              color: Color.fromRGBO(33, 27, 26, 0.95),
              border: Border(
                bottom: BorderSide(color: AppColors.cardSurface),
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
                        color: AppColors.textPrimary,
                      ),
                      tooltip: 'Back',
                    ),
                    const Text(
                      'Chat Wallpaper & Themes',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    InkWell(
                      onTap: _handleSave,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cardElevated,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: _isSaved
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: AppColors.accentLight,
                              )
                            : const Text(
                                'Save',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Scrollable Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 56),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 512),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WallpaperPickerContent(
                        config: _config,
                        variant: WallpaperPickerVariant.fullScreen,
                        onConfigChanged: (next) =>
                            setState(() => _config = next),
                      ),
                      const SizedBox(height: 24),

                      // Action Controls
                      ElevatedButton.icon(
                        onPressed: _handleSave,
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: Text(
                          _isSaved
                              ? 'Wallpaper Saved & Applied!'
                              : 'Apply Wallpaper to All Chats',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: AppColors.textPrimary,
                          minimumSize: const Size.fromHeight(46),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _handleReset,
                        icon: const Icon(Icons.rotate_left_rounded, size: 15),
                        label: const Text(
                          'Revert to Default Theme',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.cardSurface,
                          foregroundColor: AppColors.accentLight,
                          side: const BorderSide(
                            color: Color.fromRGBO(96, 67, 61, 0.40),
                          ),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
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

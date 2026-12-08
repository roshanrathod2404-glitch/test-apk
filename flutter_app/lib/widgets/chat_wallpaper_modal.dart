import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/wallpaper_styles.dart';
import 'wallpaper_picker_content.dart';

/// Admin wallpaper picker dialog with live chat preview, custom photo upload,
/// contrast dimming slider, category carousel tabs, and 35 preset cards.
class ChatWallpaperModal extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback? onUpdated;
  final ChatWallpaperConfig? initialConfig;
  final ValueChanged<ChatWallpaperConfig>? onSaveConfig;

  const ChatWallpaperModal({
    super.key,
    required this.onClose,
    this.onUpdated,
    this.initialConfig,
    this.onSaveConfig,
  });

  @override
  State<ChatWallpaperModal> createState() => _ChatWallpaperModalState();
}

class _ChatWallpaperModalState extends State<ChatWallpaperModal> {
  late ChatWallpaperConfig _config;

  @override
  void initState() {
    super.initState();
    final cfg = widget.initialConfig ?? backendService.getChatWallpaper();
    final normalizedPreset =
        (cfg.presetId != null && cfg.presetId!.isNotEmpty)
            ? cfg.presetId!
            : 'botanical';
    _config = cfg.copyWith(presetId: normalizedPreset);
  }

  void _handleSave() {
    sounds.playSend();
    if (widget.onSaveConfig != null) {
      widget.onSaveConfig!(_config);
    } else {
      backendService.setChatWallpaper(
        type: _config.type,
        presetId: _config.presetId ?? 'botanical',
        customImageUrl: _config.customImageUrl,
        clearCustomImageUrl: _config.customImageUrl == null,
        dimLevel: _config.dimLevel,
        blur: _config.blur,
      );
    }
    widget.onUpdated?.call();
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () {
              sounds.playTap();
              widget.onClose();
            },
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(
                color: const Color.fromRGBO(0, 0, 0, 0.75),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 448,
                    maxHeight: MediaQuery.of(context).size.height * 0.92,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cardElevated),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.55),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header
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
                                    border: Border.all(
                                      color: AppColors.cardElevated,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.palette_outlined,
                                    size: 20,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Chat Wallpaper & Theme',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Earth-toned presets (${kWallpaperPresets.length} designs) & custom',
                                        style: const TextStyle(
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
                                      color: Color.fromRGBO(56, 42, 40, 0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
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
                          const SizedBox(height: 12),

                          // Shared Picker Body
                          WallpaperPickerContent(
                            config: _config,
                            variant: WallpaperPickerVariant.adminModal,
                            onConfigChanged: (next) =>
                                setState(() => _config = next),
                          ),
                          const SizedBox(height: 16),

                          // Action Footer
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
                                        color: Color.fromRGBO(96, 67, 61, 0.4),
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
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Save & Apply',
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
          ),
        ],
      ),
    );
  }
}

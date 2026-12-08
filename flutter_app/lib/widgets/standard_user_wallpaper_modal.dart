import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/wallpaper_styles.dart';
import 'wallpaper_picker_content.dart';

/// Standard user wallpaper & theme modal (bottom-sheet on mobile, dialog on wide screens).
class StandardUserWallpaperModal extends StatefulWidget {
  final ChatWallpaperConfig initialConfig;
  final ValueChanged<ChatWallpaperConfig> onSave;
  final VoidCallback onClose;

  const StandardUserWallpaperModal({
    super.key,
    required this.initialConfig,
    required this.onSave,
    required this.onClose,
  });

  @override
  State<StandardUserWallpaperModal> createState() =>
      _StandardUserWallpaperModalState();
}

class _StandardUserWallpaperModalState
    extends State<StandardUserWallpaperModal> {
  late ChatWallpaperConfig _config;

  @override
  void initState() {
    super.initState();
    final normalizedPreset = (widget.initialConfig.presetId != null &&
            widget.initialConfig.presetId!.isNotEmpty)
        ? widget.initialConfig.presetId!
        : 'botanical';
    _config = widget.initialConfig.copyWith(presetId: normalizedPreset);
  }

  void _handleApply() {
    sounds.playSend();
    widget.onSave(_config);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final isWide = screen.width >= 600;

    final modalCard = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 430,
        maxHeight: isWide ? screen.height * 0.88 : screen.height * 0.90,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.bgBase,
          borderRadius: isWide
              ? BorderRadius.circular(24)
              : const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: const Color.fromRGBO(96, 67, 61, 0.7)),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.55),
              blurRadius: 30,
              offset: Offset(0, -4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Fixed Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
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
                      border: Border.all(color: AppColors.cardElevated),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chat Wallpaper & Theme',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textBright,
                          ),
                        ),
                        Text(
                          '${kWallpaperPresets.length} presets & custom photo',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      sounds.playTap();
                      widget.onClose();
                    },
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.accentLight,
                    ),
                    tooltip: 'Close wallpaper settings',
                  ),
                ],
              ),
            ),

            // Single Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: WallpaperPickerContent(
                  config: _config,
                  variant: WallpaperPickerVariant.standardModal,
                  onConfigChanged: (next) => setState(() => _config = next),
                ),
              ),
            ),

            // Fixed Bottom Action Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: AppColors.bgHeader,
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
                        side: const BorderSide(color: AppColors.borderWarm),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _handleApply,
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text(
                        'Save & Apply',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: AppColors.textBright,
                        minimumSize: const Size.fromHeight(44),
                        elevation: 0,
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
    );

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
            child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
          ),
          Align(
            alignment: isWide ? Alignment.center : Alignment.bottomCenter,
            child: Padding(
              padding: isWide ? const EdgeInsets.all(16) : EdgeInsets.zero,
              child: GestureDetector(
                onTap: () {},
                child: modalCard,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

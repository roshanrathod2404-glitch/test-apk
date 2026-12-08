import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

class ImageViewerData {
  final String url;
  final String title;

  const ImageViewerData({
    required this.url,
    required this.title,
  });
}

/// Full-screen modal previewing shared images with download/save action,
/// matching src/components/ImageViewerModal.tsx.
class ImageViewerModal extends StatefulWidget {
  final ImageViewerData? image;
  final VoidCallback onClose;

  const ImageViewerModal({
    super.key,
    required this.image,
    required this.onClose,
  });

  @override
  State<ImageViewerModal> createState() => _ImageViewerModalState();
}

class _ImageViewerModalState extends State<ImageViewerModal> {
  bool _savedFeedback = false;
  Timer? _feedbackTimer;

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    super.dispose();
  }

  Uint8List? _decodeDataImage(String url) {
    if (!url.toLowerCase().startsWith('data:image/')) return null;
    final commaIdx = url.indexOf('base64,');
    if (commaIdx == -1) return null;
    try {
      final b64 = url.substring(commaIdx + 7).replaceAll(RegExp(r'\s+'), '');
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSaveImage(String safeUrl, String safeTitle) async {
    sounds.playTap();
    final bytes = _decodeDataImage(safeUrl);
    if (bytes != null) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final fileName =
            safeTitle.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        await XFile.fromData(bytes, name: fileName)
            .saveTo('${dir.path}/$fileName');
      } catch (_) {
        // Non-fatal in sandboxed environments
      }
    } else if (safeUrl.startsWith('https://')) {
      final uri = Uri.tryParse(safeUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }

    if (!mounted) return;
    setState(() => _savedFeedback = true);
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _savedFeedback = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    if (image == null) return const SizedBox.shrink();

    final safeImageUrl =
        sanitizeMediaUrl(image.url, MediaUrlContext.image);
    final sanitizedTitle = sanitizeText(
      image.title.isNotEmpty ? image.title : 'smartfit-image.jpg',
      200,
    );
    final safeTitle =
        sanitizedTitle.isNotEmpty ? sanitizedTitle : 'smartfit-image.jpg';
    final dataBytes = _decodeDataImage(safeImageUrl);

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
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.90)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.65),
                        blurRadius: 32,
                        offset: Offset(0, 16),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Top bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFF2A201F),
                          border: Border(
                            bottom: BorderSide(color: AppColors.cardSurface),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.image_outlined,
                              size: 16,
                              color: AppColors.accentLight,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                safeTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
                                  color: AppColors.cardSurface,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Image container
                      Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          minHeight: 300,
                          maxHeight: MediaQuery.sizeOf(context).height * 0.60,
                        ),
                        color: const Color.fromRGBO(0, 0, 0, 0.40),
                        padding: const EdgeInsets.all(16),
                        alignment: Alignment.center,
                        child: safeImageUrl.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: dataBytes != null
                                    ? Image.memory(
                                        dataBytes,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Text(
                                          'Image preview unavailable',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.accentLight,
                                          ),
                                        ),
                                      )
                                    : Image.network(
                                        safeImageUrl,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Text(
                                          'Image preview unavailable',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.accentLight,
                                          ),
                                        ),
                                      ),
                              )
                            : const Text(
                                'Image preview unavailable',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.accentLight,
                                ),
                              ),
                      ),

                      // Footer
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFF2A201F),
                          border: Border(
                            top: BorderSide(color: AppColors.cardSurface),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Shared in Wellness Chat',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.accentLight,
                              ),
                            ),
                            if (safeImageUrl.isNotEmpty)
                              InkWell(
                                onTap: () => _handleSaveImage(
                                  safeImageUrl,
                                  safeTitle,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardElevated,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: _savedFeedback
                                        ? const [
                                            Icon(
                                              Icons.check_circle_outline_rounded,
                                              size: 14,
                                              color: Color(0xFF8FC18B),
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Saved',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ]
                                        : const [
                                            Icon(
                                              Icons.download_rounded,
                                              size: 14,
                                              color: AppColors.textPrimary,
                                            ),
                                            SizedBox(width: 6),
                                            Text(
                                              'Save Image',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textPrimary,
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

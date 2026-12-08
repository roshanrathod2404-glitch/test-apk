import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

/// Modal PDF previewer using Syncfusion Flutter PDF Viewer with strict
/// base64-PDF verification matching src/components/PdfViewerModal.tsx.
class PdfViewerModal extends StatefulWidget {
  final SharedMedia? media;
  final VoidCallback onClose;

  const PdfViewerModal({
    super.key,
    required this.media,
    required this.onClose,
  });

  @override
  State<PdfViewerModal> createState() => _PdfViewerModalState();
}

class _PdfViewerModalState extends State<PdfViewerModal> {
  bool _savedFeedback = false;
  Timer? _feedbackTimer;

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    super.dispose();
  }

  Uint8List? _decodePdfBytes(String safePdfUrl) {
    if (!safePdfUrl.toLowerCase().startsWith('data:application/pdf')) {
      return null;
    }
    final commaIdx = safePdfUrl.indexOf('base64,');
    if (commaIdx == -1) return null;
    try {
      final b64 =
          safePdfUrl.substring(commaIdx + 7).replaceAll(RegExp(r'\s+'), '');
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSavePdf(Uint8List pdfBytes, String safeFileName) async {
    sounds.playTap();
    try {
      final dir = await getApplicationDocumentsDirectory();
      final cleanName =
          safeFileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      await XFile.fromData(pdfBytes, name: cleanName)
          .saveTo('${dir.path}/$cleanName');
    } catch (_) {
      // Non-fatal in sandboxed environments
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
    final media = widget.media;
    if (media == null) return const SizedBox.shrink();

    final safePdfUrl = sanitizeMediaUrl(media.url, MediaUrlContext.pdf);
    final sanitizedName = sanitizeText(
      media.name.isNotEmpty ? media.name : 'document.pdf',
      200,
    );
    final safeFileName =
        sanitizedName.isNotEmpty ? sanitizedName : 'document.pdf';
    final pdfBytes = _decodePdfBytes(safePdfUrl);
    final hasValidUrl = safePdfUrl.isNotEmpty && pdfBytes != null;
    final sizeHeight = MediaQuery.sizeOf(context).height;

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.80)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 512,
                  maxHeight: sizeHeight * 0.90,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color.fromRGBO(145, 107, 96, 0.40),
                    ),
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
                      // Top Bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.bgBase,
                          border: Border(
                            bottom: BorderSide(
                              color: Color.fromRGBO(145, 107, 96, 0.30),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.cardElevated,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.description_outlined,
                                size: 20,
                                color: AppColors.accentLight,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    safeFileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    media.size.isNotEmpty
                                        ? '${media.size} · Document'
                                        : 'Document Attachment',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ],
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

                      // Document Preview Area
                      Flexible(
                        child: Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(minHeight: 340),
                          color: const Color(0xFF2A201F),
                          padding: const EdgeInsets.all(16),
                          child: hasValidUrl
                              ? Container(
                                  height: sizeHeight * 0.58,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        232,
                                        216,
                                        206,
                                        0.20,
                                      ),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: SfPdfViewer.memory(pdfBytes),
                                )
                              : Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 340),
                                    child: Container(
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: AppColors.bgBase,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color.fromRGBO(
                                            96,
                                            67,
                                            61,
                                            0.50,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              color: AppColors.cardSurface,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            child: const Icon(
                                              Icons.description_outlined,
                                              size: 24,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            safeFileName,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textBright,
                                            ),
                                          ),
                                          if (media.size.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              'Size: ${media.size}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.accentLight,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 12),
                                          const Text(
                                            'This local file preview is either unavailable or restricted to verified PDF attachments.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted,
                                              height: 1.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),

                      // Footer Actions
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.bgBase,
                          border: Border(
                            top: BorderSide(
                              color: Color.fromRGBO(145, 107, 96, 0.30),
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              media.timestamp.isNotEmpty
                                  ? media.timestamp
                                  : 'Shared attachment',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.accentLight,
                              ),
                            ),
                            if (hasValidUrl)
                              InkWell(
                                onTap: () =>
                                    _handleSavePdf(pdfBytes, safeFileName),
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
                                              'Save PDF',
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

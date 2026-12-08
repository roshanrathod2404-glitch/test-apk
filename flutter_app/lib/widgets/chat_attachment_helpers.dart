import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/security.dart';

enum AttachmentCategory { audio, media, documents, all }

class EmptyStateAlert {
  final AttachmentCategory category;
  final String title;
  final String message;

  const EmptyStateAlert({
    required this.category,
    required this.title,
    required this.message,
  });
}

ImageProvider? resolveChatImageProvider(
  String? rawUrl,
  MediaUrlContext urlContext,
) {
  final safeUrl = sanitizeMediaUrl(rawUrl, urlContext);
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

String formatFileSize(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024.0;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024.0;
  return '${mb.toStringAsFixed(1)} MB';
}

MediaType inferMediaType(String fileName, String mimeHint) {
  final mime = mimeHint.toLowerCase();
  final name = fileName.toLowerCase();
  if (mime.startsWith('image/') ||
      RegExp(r'\.(jpg|jpeg|png|gif|webp|svg|bmp|heic|avif)$')
          .hasMatch(name)) {
    return MediaType.image;
  }
  if (mime.startsWith('video/') ||
      RegExp(r'\.(mp4|mov|avi|mkv|webm|m4v|3gp|flv)$').hasMatch(name)) {
    return MediaType.video;
  }
  if (mime == 'application/pdf' || name.endsWith('.pdf')) {
    return MediaType.pdf;
  }
  if (mime.startsWith('audio/') ||
      RegExp(r'\.(mp3|wav|ogg|m4a|aac|flac|wma)$').hasMatch(name)) {
    return MediaType.audio;
  }
  if (RegExp(r'\.(doc|docx|txt|rtf|csv|xls|xlsx|ppt|pptx|odt|md|json|xml)$')
          .hasMatch(name) ||
      mime.contains('document') ||
      mime.contains('text') ||
      mime.contains('sheet') ||
      mime.contains('presentation')) {
    return MediaType.document;
  }
  return MediaType.file;
}

String mimeForMedia(String fileName, MediaType type, String mimeHint) {
  if (mimeHint.isNotEmpty) return mimeHint;
  final ext =
      fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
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
      if (ext == 'csv') return 'text/csv';
      if (ext == 'txt' || ext == 'md') return 'text/plain';
      return 'application/x-smartfit-document';
    case MediaType.file:
      return 'application/octet-stream';
  }
}

class ChatAttachMenu extends StatelessWidget {
  final VoidCallback onDismiss;
  final VoidCallback onPickMedia;
  final VoidCallback onPickDocuments;
  final VoidCallback onPickAudio;
  final VoidCallback onPickAllFiles;

  const ChatAttachMenu({
    super.key,
    required this.onDismiss,
    required this.onPickMedia,
    required this.onPickDocuments,
    required this.onPickAudio,
    required this.onPickAllFiles,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = screenWidth - 40 > 336 ? 336.0 : screenWidth - 40;

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: onDismiss,
          child: Container(color: const Color.fromRGBO(0, 0, 0, 0.50)),
        ),
        Positioned(
          left: 12,
          bottom: 74,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 336,
              minWidth: 280,
              maxHeight: MediaQuery.sizeOf(context).height * 0.65,
            ),
            child: Container(
              width: menuWidth,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardElevated),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.85),
                    blurRadius: 40,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.only(bottom: 12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Color.fromRGBO(96, 67, 61, 0.60),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.cardElevated,
                            ),
                          ),
                          child: const Icon(
                            Icons.attach_file_rounded,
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
                                'Share & Attach',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Send files from your device',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.accentLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: onDismiss,
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _AttachCategoryCard(
                          icon: Icons.image_outlined,
                          title: 'Photos & Videos',
                          subtitle: 'Gallery & Camera',
                          onTap: onPickMedia,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AttachCategoryCard(
                          icon: Icons.description_outlined,
                          title: 'Documents & PDFs',
                          subtitle: 'Files & Reports',
                          onTap: onPickDocuments,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AttachCategoryCard(
                          icon: Icons.music_note_outlined,
                          title: 'Audio',
                          subtitle: 'Music & Recordings',
                          onTap: onPickAudio,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AttachCategoryCard(
                          icon: Icons.inventory_2_outlined,
                          title: 'More',
                          subtitle: 'All Local Files',
                          onTap: onPickAllFiles,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AttachCategoryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AttachCategoryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.cardElevated),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.cardElevated, AppColors.cardDark],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color.fromRGBO(145, 107, 96, 0.50),
                ),
              ),
              child: Icon(icon, size: 20, color: AppColors.accentLight),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.accentLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatEmptyAttachmentAlertModal extends StatelessWidget {
  final EmptyStateAlert alert;
  final VoidCallback onDismiss;
  final VoidCallback onBrowseAllFiles;

  const ChatEmptyAttachmentAlertModal({
    super.key,
    required this.alert,
    required this.onDismiss,
    required this.onBrowseAllFiles,
  });

  @override
  Widget build(BuildContext context) {
    final iconData = switch (alert.category) {
      AttachmentCategory.audio => Icons.music_note_outlined,
      AttachmentCategory.documents => Icons.description_outlined,
      AttachmentCategory.media => Icons.image_outlined,
      AttachmentCategory.all => Icons.inventory_2_outlined,
    };

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onDismiss,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A1F1D),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.cardSurface,
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: AppColors.cardElevated),
                            ),
                            child: Icon(
                              iconData,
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
                                  alert.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  alert.message,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.45,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.only(top: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Color.fromRGBO(96, 67, 61, 0.50),
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ElevatedButton.icon(
                              onPressed: onBrowseAllFiles,
                              icon: const Icon(
                                Icons.inventory_2_outlined,
                                size: 16,
                                color: AppColors.accentLight,
                              ),
                              label: const Text(
                                "Browse All Files ('More' Option)",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.cardElevated,
                                foregroundColor: AppColors.textPrimary,
                                elevation: 1,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: onDismiss,
                              child: const Text(
                                'Dismiss',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.accentLight,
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

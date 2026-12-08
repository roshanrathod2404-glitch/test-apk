import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import '../utils/security.dart';

String contactInitialsFor(String rawName) {
  final parts = rawName
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .toList();
  if (parts.isEmpty) return 'SF';
  return parts.map((p) => p[0].toUpperCase()).join();
}

ImageProvider? resolvePersonImageProvider(
  String? rawUrl,
  MediaUrlContext contextType,
) {
  final safe = sanitizeMediaUrl(rawUrl, contextType);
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

class PickedAvatarResult {
  final String? dataUrl;
  final String? error;
  final bool cancelled;

  const PickedAvatarResult({
    this.dataUrl,
    this.error,
    this.cancelled = false,
  });
}

Future<PickedAvatarResult> pickAndValidateContactAvatar(
  ImagePicker picker,
) async {
  try {
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 420,
      maxHeight: 420,
      imageQuality: 72,
    );
    if (picked == null) {
      return const PickedAvatarResult(cancelled: true);
    }
    final Uint8List bytes = await picked.readAsBytes();
    final ext = picked.name.contains('.')
        ? picked.name.split('.').last.toLowerCase()
        : 'jpg';
    final resolvedMime = picked.mimeType ??
        (ext == 'png'
            ? 'image/png'
            : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg');

    final check = validateUploadFile(
      fileName: picked.name,
      sizeBytes: bytes.length,
      mimeType: resolvedMime,
      kind: UploadFileKind.image,
    );
    if (!check.valid) {
      return PickedAvatarResult(
        error: check.reason ?? 'Unsupported image file.',
      );
    }

    if (!verifyFileSignatureBytes(
      bytes,
      ExpectedSignatureCategory.image,
      mimeType: resolvedMime,
    )) {
      return const PickedAvatarResult(
        error: 'Image content does not match an allowed image format.',
      );
    }

    final dataUrl = 'data:$resolvedMime;base64,${base64Encode(bytes)}';
    return PickedAvatarResult(dataUrl: dataUrl);
  } catch (_) {
    return const PickedAvatarResult(error: 'Unable to pick image.');
  }
}

class ArchiveNavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final bool badgeHighlighted;
  final VoidCallback onTap;

  const ArchiveNavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    this.badgeHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF2D2321),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3D2E2B)),
              ),
              child: Icon(icon, size: 20, color: AppColors.accentLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textBright,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeHighlighted
                    ? AppColors.accentPrimary
                    : AppColors.bgHeader,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.borderWarm),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: badgeHighlighted ? null : 'monospace',
                  fontWeight: FontWeight.w500,
                  color:
                      badgeHighlighted ? Colors.white : const Color(0xFFD8C4BC),
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class WarmToggleSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const WarmToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 48,
        height: 26,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? AppColors.accentPrimary : AppColors.bgHeader,
          borderRadius: BorderRadius.circular(999),
          border: value ? null : Border.all(color: AppColors.borderWarm),
        ),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.35),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

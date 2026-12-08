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

class ProfileAvatarPreviewData {
  final String? avatarUrl;
  final String name;
  final String? subtitle;

  const ProfileAvatarPreviewData({
    this.avatarUrl,
    required this.name,
    this.subtitle,
  });
}

/// Circular DP preview modal with spring animation, initials fallback,
/// and photo save action matching src/components/ProfilePictureModal.tsx.
class ProfilePictureModal extends StatefulWidget {
  final ProfileAvatarPreviewData? data;
  final VoidCallback onClose;

  const ProfilePictureModal({
    super.key,
    required this.data,
    required this.onClose,
  });

  @override
  State<ProfilePictureModal> createState() => _ProfilePictureModalState();
}

class _ProfilePictureModalState extends State<ProfilePictureModal> {
  bool _imageFailed = false;
  bool _savedFeedback = false;

  @override
  void didUpdateWidget(covariant ProfilePictureModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data?.avatarUrl != widget.data?.avatarUrl) {
      _imageFailed = false;
      _savedFeedback = false;
    }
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

  Future<void> _savePhoto(String url, String name) async {
    sounds.playTap();
    final safeUrl = sanitizeMediaUrl(url, MediaUrlContext.avatar);
    final bytes = _decodeDataImage(safeUrl);
    if (bytes != null) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final fileName =
            '${name.replaceAll(RegExp(r'\s+'), '_')}_profile.jpg';
        await XFile.fromData(bytes, name: fileName)
            .saveTo('${dir.path}/$fileName');
      } catch (_) {}
    } else if (safeUrl.startsWith('https://')) {
      final uri = Uri.tryParse(safeUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
    if (!mounted) return;
    setState(() => _savedFeedback = true);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data == null) return const SizedBox.shrink();

    final parts =
        data.name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    final initials = parts.isNotEmpty
        ? parts.map((w) => w[0].toUpperCase()).join()
        : 'SF';

    final rawAvatar = data.avatarUrl ?? '';
    final safeAvatar = sanitizeMediaUrl(rawAvatar, MediaUrlContext.avatar);
    final showPhoto = safeAvatar.isNotEmpty && !_imageFailed;
    final dataBytes = showPhoto ? _decodeDataImage(safeAvatar) : null;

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
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.80)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.86, end: 1.0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(33, 27, 26, 0.95),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color.fromRGBO(255, 255, 255, 0.10),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.60),
                          blurRadius: 50,
                          offset: Offset(0, 20),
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
                            color: Color.fromRGBO(26, 20, 19, 0.70),
                            border: Border(
                              bottom: BorderSide(
                                color: Color.fromRGBO(255, 255, 255, 0.10),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textBright,
                                      ),
                                    ),
                                    if (data.subtitle != null &&
                                        data.subtitle!.isNotEmpty)
                                      Text(
                                        data.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              InkWell(
                                onTap: () {
                                  sounds.playTap();
                                  widget.onClose();
                                },
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.cardSurface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        255,
                                        255,
                                        255,
                                        0.10,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.textBright,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Central Circular Avatar Canvas
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(24),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.cardDark,
                                Color(0xFF181211),
                              ],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 256,
                            height: 256,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.cardElevDark,
                              border: Border.all(
                                color: const Color(0xFF523B36),
                                width: 4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color.fromRGBO(0, 0, 0, 0.55),
                                  blurRadius: 28,
                                  offset: Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: showPhoto
                                  ? (dataBytes != null
                                      ? Image.memory(
                                          dataBytes,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) {
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              if (mounted) {
                                                setState(
                                                  () => _imageFailed = true,
                                                );
                                              }
                                            });
                                            return _DefaultAvatarFallback(
                                              initials: initials,
                                            );
                                          },
                                        )
                                      : Image.network(
                                          safeAvatar,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) {
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              if (mounted) {
                                                setState(
                                                  () => _imageFailed = true,
                                                );
                                              }
                                            });
                                            return _DefaultAvatarFallback(
                                              initials: initials,
                                            );
                                          },
                                        ))
                                  : _DefaultAvatarFallback(initials: initials),
                            ),
                          ),
                        ),

                        // Bottom Actions Bar
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          decoration: const BoxDecoration(
                            color: Color.fromRGBO(26, 20, 19, 0.70),
                            border: Border(
                              top: BorderSide(
                                color: Color.fromRGBO(255, 255, 255, 0.10),
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                showPhoto
                                    ? 'Full Profile Picture'
                                    : 'Default Avatar',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              if (safeAvatar.isNotEmpty)
                                InkWell(
                                  onTap: () =>
                                      _savePhoto(safeAvatar, data.name),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF3B2925),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.10,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _savedFeedback
                                              ? Icons.check_rounded
                                              : Icons.download_rounded,
                                          size: 14,
                                          color: _savedFeedback
                                              ? AppColors.success
                                              : AppColors.accentLight,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _savedFeedback
                                              ? 'Saved'
                                              : 'Save Photo',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textBright,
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
          ),
        ],
      ),
    );
  }
}

class _DefaultAvatarFallback extends StatelessWidget {
  final String initials;

  const _DefaultAvatarFallback({required this.initials});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.person_outline_rounded,
            size: 80,
            color: AppColors.textSecondary.withAlpha(153),
          ),
          const SizedBox(height: 8),
          Text(
            initials,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              fontFamily: 'monospace',
              color: AppColors.textBright,
            ),
          ),
        ],
      ),
    );
  }
}

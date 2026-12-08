import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'person_info_widgets.dart';

enum _MediaTab { byThem, byMe, docs }

class PersonInfoMediaView extends StatefulWidget {
  final String savedName;
  final List<SharedMedia> photosGivenByThem;
  final List<SharedMedia> photosGivenByMe;
  final List<SharedMedia> documentsShared;
  final VoidCallback onBack;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const PersonInfoMediaView({
    super.key,
    required this.savedName,
    required this.photosGivenByThem,
    required this.photosGivenByMe,
    required this.documentsShared,
    required this.onBack,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<PersonInfoMediaView> createState() => _PersonInfoMediaViewState();
}

class _PersonInfoMediaViewState extends State<PersonInfoMediaView> {
  _MediaTab _mediaTab = _MediaTab.byThem;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeep,
      body: Column(
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: const BoxDecoration(
              color: Color.fromRGBO(30, 23, 22, 0.95),
              border: Border(
                bottom: BorderSide(color: Color(0xFF2C2220)),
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
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: AppColors.textBright,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Shared Media & Files',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textBright,
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text(
                            widget.savedName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
            ),
          ),

          // Segment Tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF181211),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2A201E)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _MediaSegmentButton(
                      label:
                          'Given by them (${widget.photosGivenByThem.length})',
                      selected: _mediaTab == _MediaTab.byThem,
                      onTap: () {
                        sounds.playTap();
                        setState(() => _mediaTab = _MediaTab.byThem);
                      },
                    ),
                  ),
                  Expanded(
                    child: _MediaSegmentButton(
                      label: 'Given by you (${widget.photosGivenByMe.length})',
                      selected: _mediaTab == _MediaTab.byMe,
                      onTap: () {
                        sounds.playTap();
                        setState(() => _mediaTab = _MediaTab.byMe);
                      },
                    ),
                  ),
                  Expanded(
                    child: _MediaSegmentButton(
                      label: 'PDFs (${widget.documentsShared.length})',
                      selected: _mediaTab == _MediaTab.docs,
                      onTap: () {
                        sounds.playTap();
                        setState(() => _mediaTab = _MediaTab.docs);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Content
          Expanded(
            child: _mediaTab == _MediaTab.byThem
                ? _buildPhotoGrid(
                    photos: widget.photosGivenByThem,
                    emptyTitle: 'No Photos Received Yet',
                    emptySubtitle:
                        'Photos sent to you by ${widget.savedName} will appear here.',
                  )
                : _mediaTab == _MediaTab.byMe
                    ? _buildPhotoGrid(
                        photos: widget.photosGivenByMe,
                        emptyTitle: 'No Photos Given By You',
                        emptySubtitle:
                            'Photos you send in this chat will be cataloged here.',
                      )
                    : _buildDocsList(widget.documentsShared),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGrid({
    required List<SharedMedia> photos,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (photos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(56, 42, 40, 0.40),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.cardElevated),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.image_outlined,
                size: 32,
                color: AppColors.accentPrimary,
              ),
              const SizedBox(height: 8),
              Text(
                emptyTitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      itemCount: photos.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 4 / 3,
      ),
      itemBuilder: (context, idx) {
        final photo = photos[idx];
        final provider = resolvePersonImageProvider(
          photo.url,
          photo.type == MediaType.image
              ? MediaUrlContext.image
              : MediaUrlContext.video,
        );
        return GestureDetector(
          onTap: () {
            sounds.playTap();
            widget.onOpenImage(photo.url, photo.name);
          },
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardElevated),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (provider != null)
                  Image(image: provider, fit: BoxFit.cover)
                else
                  const Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 24,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Color.fromRGBO(0, 0, 0, 0.85),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Text(
                      photo.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDocsList(List<SharedMedia> docs) {
    if (docs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(56, 42, 40, 0.40),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.cardElevated),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.description_outlined,
                size: 32,
                color: AppColors.accentPrimary,
              ),
              SizedBox(height: 8),
              Text(
                'No Documents Shared',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Wellness reports, protocols, and PDF attachments appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final doc = docs[idx];
        return InkWell(
          onTap: () {
            sounds.playTap();
            widget.onOpenPdf(doc);
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color.fromRGBO(96, 67, 61, 0.60),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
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
                        doc.name,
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
                        '${doc.size} · Tap to inspect',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.accentLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: AppColors.accentLight,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MediaSegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MediaSegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.cardSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(
                  color: const Color.fromRGBO(78, 57, 53, 0.60),
                )
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.textBright : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

enum _ReportTabFilter { all, pending, submitted }

class _PendingUploadMedia {
  final MediaType type;
  final String url;
  final String name;
  final String size;
  final Uint8List? previewBytes;

  const _PendingUploadMedia({
    required this.type,
    required this.url,
    required this.name,
    required this.size,
    this.previewBytes,
  });
}

class _ReportCategoryMeta {
  final String label;
  final IconData icon;

  const _ReportCategoryMeta(this.label, this.icon);
}

const Map<ReportCategory, _ReportCategoryMeta> _kReportCategoryMeta = {
  ReportCategory.bca: _ReportCategoryMeta(
    'BCA Report',
    Icons.monitor_heart_outlined,
  ),
  ReportCategory.lunch: _ReportCategoryMeta(
    'Nutrition Log',
    Icons.restaurant_outlined,
  ),
  ReportCategory.walking: _ReportCategoryMeta(
    'Walking Update',
    Icons.directions_walk_rounded,
  ),
  ReportCategory.water: _ReportCategoryMeta(
    'Hydration Check',
    Icons.water_drop_outlined,
  ),
  ReportCategory.vitals: _ReportCategoryMeta(
    'Medical / Notes',
    Icons.medical_services_outlined,
  ),
};

/// Standard user dedicated Reports page (All / Pending / Submitted filters,
/// assigned report upload sheet, and self-report creation) matching src/components/StandardUserReportsPage.tsx.
class StandardUserReportsPage extends StatefulWidget {
  const StandardUserReportsPage({super.key});

  @override
  State<StandardUserReportsPage> createState() =>
      _StandardUserReportsPageState();
}

class _StandardUserReportsPageState extends State<StandardUserReportsPage> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _selfTitleController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  late List<AssignedReport> _reports;
  _ReportTabFilter _activeFilter = _ReportTabFilter.all;

  AssignedReport? _activeReportModal;
  bool _showSelfReportModal = false;
  ReportCategory _selfCategory = ReportCategory.bca;

  _PendingUploadMedia? _uploadedMedia;
  bool _showMediaTypePrompt = false;
  String? _submissionError;
  String? _toastMessage;

  VoidCallback? _unsubscribe;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _reports = backendService.getAssignedReports();
    _unsubscribe = backendService.subscribe(_syncReports);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _toastTimer?.cancel();
    _selfTitleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _syncReports() {
    if (!mounted) return;
    setState(() {
      _reports = backendService.getAssignedReports();
    });
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  void _resetModalInputs() {
    _noteController.clear();
    _uploadedMedia = null;
    _showMediaTypePrompt = false;
    _submissionError = null;
  }

  void _openReportSheet(AssignedReport report) {
    sounds.playTap();
    setState(() {
      _showSelfReportModal = false;
      _activeReportModal = report;
      _resetModalInputs();
    });
  }

  void _openSelfReportSheet() {
    sounds.playTap();
    setState(() {
      _activeReportModal = null;
      _selfTitleController.clear();
      _selfCategory = ReportCategory.bca;
      _resetModalInputs();
      _showSelfReportModal = true;
    });
  }

  void _closeReportSheet() {
    setState(() {
      _activeReportModal = null;
      _showSelfReportModal = false;
      _resetModalInputs();
    });
  }

  String _formatSizeLabel(int sizeBytes) {
    final kb = (sizeBytes / 1024).round().clamp(1, 999999);
    if (kb > 1024) {
      return '${(kb / 1024).toStringAsFixed(1)} MB';
    }
    return '$kb KB';
  }

  String _mimeForExtension(String ext, MediaType type) {
    if (type == MediaType.image) {
      if (ext == 'png') return 'image/png';
      if (ext == 'webp') return 'image/webp';
      if (ext == 'gif') return 'image/gif';
      return 'image/jpeg';
    }
    if (type == MediaType.video) {
      if (ext == 'webm') return 'video/webm';
      if (ext == 'mov') return 'video/quicktime';
      return 'video/mp4';
    }
    if (type == MediaType.pdf) return 'application/pdf';
    if (ext == 'csv') return 'text/csv';
    if (ext == 'txt') return 'text/plain';
    return 'application/octet-stream';
  }

  Future<void> _processPickedBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeHint,
    MediaType? hintType,
  }) async {
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    final mimeLower = mimeHint.toLowerCase();

    final isVideo = hintType == MediaType.video ||
        mimeLower.startsWith('video/') ||
        ['mp4', 'mov', 'm4v', 'webm', '3gp', 'mkv', 'avi'].contains(ext);
    final isImage = !isVideo &&
        (hintType == MediaType.image ||
            mimeLower.startsWith('image/') ||
            ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'].contains(ext));
    final isPdf = !isVideo &&
        !isImage &&
        (mimeLower == 'application/pdf' || ext == 'pdf');

    final detectedType = isVideo
        ? MediaType.video
        : isImage
            ? MediaType.image
            : isPdf
                ? MediaType.pdf
                : MediaType.file;

    final limitKind = detectedType == MediaType.video
        ? UploadFileKind.video
        : detectedType == MediaType.image
            ? UploadFileKind.image
            : UploadFileKind.document;

    final resolvedMime =
        mimeHint.isNotEmpty ? mimeHint : _mimeForExtension(ext, detectedType);

    final validation = validateUploadFile(
      fileName: fileName,
      sizeBytes: bytes.length,
      mimeType: resolvedMime,
      kind: limitKind,
    );
    if (!validation.valid) {
      setState(
        () => _submissionError =
            validation.reason ?? 'Unsupported or unsafe file selected.',
      );
      return;
    }

    final sigCategory = switch (detectedType) {
      MediaType.image => ExpectedSignatureCategory.image,
      MediaType.video => ExpectedSignatureCategory.video,
      MediaType.pdf => ExpectedSignatureCategory.pdf,
      _ => ExpectedSignatureCategory.other,
    };

    if (!verifyFileSignatureBytes(
      bytes,
      sigCategory,
      mimeType: resolvedMime,
    )) {
      setState(
        () => _submissionError =
            'File content does not match its declared file format.',
      );
      return;
    }

    final sizeLabel = _formatSizeLabel(bytes.length);
    final dataUrl = 'data:$resolvedMime;base64,${base64Encode(bytes)}';

    setState(() {
      _uploadedMedia = _PendingUploadMedia(
        type: detectedType,
        url: dataUrl,
        name: fileName,
        size: sizeLabel,
        previewBytes: detectedType == MediaType.image ? bytes : null,
      );
      _showMediaTypePrompt = false;
      _submissionError = null;
    });
  }

  Future<void> _pickPhoto() async {
    sounds.playTap();
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 70,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _processPickedBytes(
        fileName: picked.name,
        bytes: bytes,
        mimeHint: picked.mimeType ?? 'image/jpeg',
        hintType: MediaType.image,
      );
    } catch (_) {
      setState(() => _submissionError = 'Unable to pick photo right now.');
    }
  }

  Future<void> _pickVideo() async {
    sounds.playTap();
    try {
      final picked = await _imagePicker.pickVideo(source: ImageSource.gallery);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      await _processPickedBytes(
        fileName: picked.name,
        bytes: bytes,
        mimeHint: picked.mimeType ?? 'video/mp4',
        hintType: MediaType.video,
      );
    } catch (_) {
      setState(() => _submissionError = 'Unable to pick video right now.');
    }
  }

  Future<void> _pickAnyFile() async {
    sounds.playTap();
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'txt',
          'csv',
          'jpg',
          'jpeg',
          'png',
          'webp',
          'mp4',
          'mov',
          'webm',
        ],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      final bytes = file.bytes;
      if (bytes == null) {
        setState(
          () => _submissionError = 'Unable to read selected file contents.',
        );
        return;
      }
      await _processPickedBytes(
        fileName: file.name,
        bytes: bytes,
        mimeHint: '',
      );
    } catch (_) {
      setState(() => _submissionError = 'Unable to pick file right now.');
    }
  }

  void _handleSubmitReport() {
    final trimmedNote = _noteController.text.trim();

    if (_activeReportModal != null) {
      if (_uploadedMedia == null && trimmedNote.isEmpty) {
        setState(
          () => _submissionError =
              'Upload a photo/video or add a short note to submit.',
        );
        return;
      }

      try {
        sounds.playChime();
        final report = _activeReportModal!;
        backendService.submitReport(
          report.id,
          trimmedNote,
          attachmentName: _uploadedMedia?.name,
          mediaPayload: _uploadedMedia != null
              ? ReportMediaPayload(
                  type: _uploadedMedia!.type,
                  url: _uploadedMedia!.url,
                  name: _uploadedMedia!.name,
                  size: _uploadedMedia!.size,
                )
              : null,
        );
        final title = report.title;
        _closeReportSheet();
        _showToast('Sent "$title" to Sir');
      } catch (err) {
        final msg = err.toString().replaceFirst('Exception: ', '').trim();
        setState(
          () => _submissionError =
              msg.isNotEmpty ? msg : 'Unable to submit report right now.',
        );
      }
      return;
    }

    if (_showSelfReportModal) {
      final fallbackTitle = _kReportCategoryMeta[_selfCategory]!.label;
      final trimmedTitle = _selfTitleController.text.trim().isNotEmpty
          ? _selfTitleController.text.trim()
          : fallbackTitle;

      if (_uploadedMedia == null && trimmedNote.isEmpty) {
        setState(
          () => _submissionError =
              'Upload a file/media or enter details for your report.',
        );
        return;
      }

      try {
        sounds.playChime();
        backendService.createSelfReport(
          category: _selfCategory,
          title: trimmedTitle,
          valueSubmitted: trimmedNote,
          attachmentName: _uploadedMedia?.name,
          mediaPayload: _uploadedMedia != null
              ? ReportMediaPayload(
                  type: _uploadedMedia!.type,
                  url: _uploadedMedia!.url,
                  name: _uploadedMedia!.name,
                  size: _uploadedMedia!.size,
                )
              : null,
        );
        _closeReportSheet();
        _showToast('Sent "$trimmedTitle" to Sir');
      } catch (err) {
        final msg = err.toString().replaceFirst('Exception: ', '').trim();
        setState(
          () => _submissionError =
              msg.isNotEmpty ? msg : 'Unable to submit report right now.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingReports =
        _reports.where((r) => r.status == ReportStatus.pending).toList();
    final submittedReports = _reports
        .where(
          (r) =>
              r.status == ReportStatus.submitted ||
              r.status == ReportStatus.reviewed,
        )
        .toList();
    final allReports = [...pendingReports, ...submittedReports];

    final displayedReports = switch (_activeFilter) {
      _ReportTabFilter.all => allReports,
      _ReportTabFilter.pending => pendingReports,
      _ReportTabFilter.submitted => submittedReports,
    };

    final isSheetOpen = _activeReportModal != null || _showSelfReportModal;

    return Container(
      color: AppColors.bgDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Dedicated Reports Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.bgHeader,
                  border: Border(
                    bottom: BorderSide(
                      color: Color.fromRGBO(255, 255, 255, 0.1),
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reports',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: AppColors.textBright,
                              ),
                            ),
                            Text(
                              pendingReports.isNotEmpty
                                  ? '${pendingReports.length} pending'
                                  : 'All caught up',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.accentLight,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          onPressed: _openSelfReportSheet,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text(
                            'New Report',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPrimary,
                            foregroundColor: AppColors.textBright,
                            elevation: 1,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Strictly 3 Filter Tabs: All, Pending, Submitted
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.bgOuter,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderWarm),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ReportFilterTab(
                              label: 'All',
                              badgeCount: pendingReports.length,
                              active: _activeFilter == _ReportTabFilter.all,
                              onTap: () {
                                sounds.playTap();
                                setState(
                                  () => _activeFilter = _ReportTabFilter.all,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _ReportFilterTab(
                              label: 'Pending',
                              badgeCount: pendingReports.length,
                              active: _activeFilter == _ReportTabFilter.pending,
                              onTap: () {
                                sounds.playTap();
                                setState(
                                  () =>
                                      _activeFilter = _ReportTabFilter.pending,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _ReportFilterTab(
                              label: 'Submitted',
                              badgeCount: 0,
                              active:
                                  _activeFilter == _ReportTabFilter.submitted,
                              onTap: () {
                                sounds.playTap();
                                setState(
                                  () => _activeFilter =
                                      _ReportTabFilter.submitted,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Reports Scrollable List
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: displayedReports.isEmpty
                      ? _buildEmptyState()
                      : Column(
                          children: displayedReports
                              .map(_buildReportCard)
                              .toList(),
                        ),
                ),
              ),
            ],
          ),

          // Toast Overlay
          if (_toastMessage != null)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color.fromRGBO(193, 160, 148, 0.3),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.45),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      _toastMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textBright,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Submission Bottom Sheet
          if (isSheetOpen) _buildSubmissionSheet(context),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final title = switch (_activeFilter) {
      _ReportTabFilter.pending => 'No pending reports right now',
      _ReportTabFilter.submitted => 'No submitted reports yet',
      _ReportTabFilter.all => 'No reports yet',
    };
    final subtitle = _activeFilter == _ReportTabFilter.pending
        ? 'You have completed all assigned check-ins, or you can submit a new update anytime.'
        : 'Tap New Report above to upload a wellness report or media update directly to Sir.';

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color.fromRGBO(193, 160, 148, 0.12),
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 28,
            color: Color(0xFF8FC18B),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textBright,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _openSelfReportSheet,
            icon: const Icon(Icons.add_rounded, size: 15),
            label: const Text(
              'Submit New Report',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: AppColors.textBright,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(AssignedReport report) {
    final meta = _kReportCategoryMeta[report.category] ??
        _kReportCategoryMeta[ReportCategory.bca]!;
    final isPending = report.status == ReportStatus.pending;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(
                  meta.icon,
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
                      report.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textBright,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${meta.label}${(report.submittedAt != null && report.submittedAt!.isNotEmpty && !isPending) ? ' · ${report.submittedAt}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              isPending
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4B2C20),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color.fromRGBO(227, 160, 107, 0.4),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: Color(0xFFF2B585),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Pending',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFF2B585),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF233625),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color.fromRGBO(143, 193, 139, 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 12,
                            color: Color(0xFF9BD196),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            report.status == ReportStatus.reviewed
                                ? 'Reviewed'
                                : 'Submitted',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF9BD196),
                            ),
                          ),
                        ],
                      ),
                    ),
            ],
          ),
          if (report.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              report.description,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFD8C4BC),
                height: 1.45,
              ),
            ),
          ],
          if (!isPending &&
              ((report.valueSubmitted ?? '').isNotEmpty ||
                  (report.attachmentName ?? '').isNotEmpty)) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.bgHeader,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color.fromRGBO(143, 193, 139, 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((report.attachmentName ?? '').isNotEmpty)
                    Text(
                      'File: ${report.attachmentName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF9BD196),
                      ),
                    ),
                  if ((report.valueSubmitted ?? '').isNotEmpty)
                    Text(
                      report.valueSubmitted!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFD8C4BC),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if ((report.coachNote ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.bgHeader,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color.fromRGBO(145, 107, 96, 0.3),
                ),
              ),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    const TextSpan(
                      text: "Sir's Note: ",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentLight,
                      ),
                    ),
                    TextSpan(text: report.coachNote!),
                  ],
                ),
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: () => _openReportSheet(report),
                icon: const Icon(Icons.upload_rounded, size: 15),
                label: const Text(
                  'Upload & Submit Report',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  foregroundColor: AppColors.textBright,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubmissionSheet(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final sheetTitle =
        _activeReportModal?.title ?? 'Submit New Report';
    final sheetSubtitle = _activeReportModal?.description ??
        'Send a photo, video, PDF, or progress note directly to Sir.';

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: _closeReportSheet,
          child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 430,
                maxHeight: screen.height * 0.90,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF221A19),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(
                    top: BorderSide(
                      color: Color.fromRGBO(255, 255, 255, 0.1),
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.55),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.cardElevated,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sheetTitle,
                                  style: GoogleFonts.outfit(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textBright,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  sheetSubtitle,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _closeReportSheet,
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      if (_showSelfReportModal) ...[
                        const Text(
                          'Report Type',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFD8C4BC),
                          ),
                        ),
                        const SizedBox(height: 4),
                        DropdownButtonFormField<ReportCategory>(
                          value: _selfCategory,
                          dropdownColor: AppColors.cardDark,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textBright,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.bgDeep,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.borderWarm),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.borderWarm),
                            ),
                          ),
                          items: ReportCategory.values.map((cat) {
                            return DropdownMenuItem<ReportCategory>(
                              value: cat,
                              child: Text(_kReportCategoryMeta[cat]!.label),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selfCategory = val);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Report Title (optional)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFD8C4BC),
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _selfTitleController,
                          maxLength: 160,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textBright,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: AppColors.bgDeep,
                            hintText:
                                'e.g. ${_kReportCategoryMeta[_selfCategory]!.label}',
                            hintStyle:
                                const TextStyle(color: AppColors.textDim),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.borderWarm),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.borderWarm),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.accentLight,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (_uploadedMedia == null) ...[
                        InkWell(
                          onTap: () {
                            sounds.playTap();
                            setState(
                              () =>
                                  _showMediaTypePrompt = !_showMediaTypePrompt,
                            );
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A201F),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color.fromRGBO(193, 160, 148, 0.45),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.upload_rounded,
                                  size: 16,
                                  color: AppColors.accentLight,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Upload File / Media',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textBright,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showMediaTypePrompt) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _PickerTypeButton(
                                  icon: Icons.videocam_outlined,
                                  label: 'Video',
                                  onTap: _pickVideo,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PickerTypeButton(
                                  icon: Icons.image_outlined,
                                  label: 'Photo',
                                  onTap: _pickPhoto,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _PickerTypeButton(
                                  icon: Icons.description_outlined,
                                  label: 'Any File',
                                  onTap: _pickAnyFile,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.bgDeep,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color.fromRGBO(193, 160, 148, 0.3),
                            ),
                          ),
                          child: Column(
                            children: [
                              if (_uploadedMedia!.type == MediaType.image &&
                                  _uploadedMedia!.previewBytes != null) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    _uploadedMedia!.previewBytes!,
                                    width: double.infinity,
                                    height: 144,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              Row(
                                children: [
                                  Icon(
                                    _uploadedMedia!.type == MediaType.image
                                        ? Icons.image_outlined
                                        : (_uploadedMedia!.type ==
                                                MediaType.video
                                            ? Icons.videocam_outlined
                                            : Icons.description_outlined),
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _uploadedMedia!.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textBright,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '(${_uploadedMedia!.size})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    onTap: () =>
                                        setState(() => _uploadedMedia = null),
                                    child: const Text(
                                      'Remove',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFE3A06B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      const Text(
                        'Note / Message (optional)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFD8C4BC),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _noteController,
                        maxLines: 2,
                        maxLength: 2000,
                        onChanged: (_) {
                          if (_submissionError != null) {
                            setState(() => _submissionError = null);
                          }
                        },
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textBright,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: AppColors.bgDeep,
                          hintText: 'Add a short note or message if needed...',
                          hintStyle: const TextStyle(color: AppColors.textDim),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.borderWarm),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.borderWarm),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.accentLight,
                            ),
                          ),
                        ),
                      ),
                      if (_submissionError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _submissionError!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFE3A06B),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _handleSubmitReport,
                          icon: const Icon(Icons.send_rounded, size: 16),
                          label: const Text(
                            'Submit Report',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPrimary,
                            foregroundColor: AppColors.textBright,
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
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportFilterTab extends StatelessWidget {
  final String label;
  final int badgeCount;
  final bool active;
  final VoidCallback onTap;

  const _ReportFilterTab({
    required this.label,
    required this.badgeCount,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.accentPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active ? AppColors.textBright : AppColors.textMuted,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? const Color.fromRGBO(26, 20, 19, 0.4)
                      : const Color(0xFF4B2C20),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? AppColors.textBright
                        : const Color(0xFFF2B585),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PickerTypeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PickerTypeButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.bgDeep,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderWarm),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.accentLight),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textBright,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';
import 'person_info_widgets.dart';

class PersonInfoReportsSection extends StatefulWidget {
  final String firstName;
  final List<AssignedReport> submittedReports;
  final VoidCallback onOpenAssignModal;
  final ValueChanged<SharedMedia> onOpenPdf;
  final void Function(String url, String title) onOpenImage;

  const PersonInfoReportsSection({
    super.key,
    required this.firstName,
    required this.submittedReports,
    required this.onOpenAssignModal,
    required this.onOpenPdf,
    required this.onOpenImage,
  });

  @override
  State<PersonInfoReportsSection> createState() =>
      _PersonInfoReportsSectionState();
}

class _PersonInfoReportsSectionState extends State<PersonInfoReportsSection> {
  final TextEditingController _coachNoteCtrl = TextEditingController();
  String? _reviewingReportId;

  @override
  void dispose() {
    _coachNoteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reports = widget.submittedReports;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text(
                      'CUSTOMER REPORTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (reports.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cardDark,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.borderWarm),
                        ),
                        child: Text(
                          '${reports.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: Color(0xFFD8C4BC),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                InkWell(
                  onTap: () {
                    sounds.playTap();
                    widget.onOpenAssignModal();
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 14,
                          color: AppColors.textBright,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Assign Report',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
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
          if (reports.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderWarm),
              ),
              child: Text(
                'No reports assigned or submitted for ${widget.firstName} yet.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            for (final rep in reports) ...[
              _buildReportCard(rep),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _buildReportCard(AssignedReport rep) {
    final isPending = rep.status == ReportStatus.pending;
    final isReviewed = rep.status == ReportStatus.reviewed;
    final isReviewingThis = _reviewingReportId == rep.id;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rep.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textBright,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPending
                          ? 'Due: ${rep.deadlineTime}'
                          : (rep.submittedAt ?? 'Submitted'),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPending
                      ? const Color(0xFF4B2C20)
                      : (isReviewed
                          ? const Color(0xFF2E3828)
                          : const Color(0xFF233625)),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isPending
                        ? const Color.fromRGBO(227, 160, 107, 0.40)
                        : const Color.fromRGBO(155, 209, 150, 0.40),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPending
                          ? Icons.access_time_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 12,
                      color: isPending
                          ? const Color(0xFFF2B585)
                          : const Color(0xFF9BD196),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isPending
                          ? 'Pending'
                          : (isReviewed ? 'Reviewed' : 'Submitted'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isPending
                            ? const Color(0xFFF2B585)
                            : const Color(0xFF9BD196),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  sounds.playTap();
                  backendService.deleteReport(rep.id);
                },
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: const EdgeInsets.all(4),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 15,
                  color: AppColors.textMuted,
                ),
                tooltip: 'Delete report',
              ),
            ],
          ),
          if (rep.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              rep.description,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppColors.textMuted,
              ),
            ),
          ],
          if (rep.valueSubmitted != null && rep.valueSubmitted!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              rep.valueSubmitted!,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFFD8C4BC),
              ),
            ),
          ],
          if (rep.submittedMedia != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bgHeader,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderWarm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rep.submittedMedia!.type == MediaType.image) ...[
                    Builder(
                      builder: (context) {
                        final p = resolvePersonImageProvider(
                          rep.submittedMedia!.url,
                          MediaUrlContext.image,
                        );
                        if (p == null) return const SizedBox.shrink();
                        return GestureDetector(
                          onTap: () => widget.onOpenImage(
                            rep.submittedMedia!.url,
                            rep.submittedMedia!.name,
                          ),
                          child: Container(
                            height: 128,
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.black26,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image(image: p, fit: BoxFit.cover),
                          ),
                        );
                      },
                    ),
                  ],
                  Row(
                    children: [
                      Icon(
                        rep.submittedMedia!.type == MediaType.image
                            ? Icons.image_outlined
                            : (rep.submittedMedia!.type == MediaType.video
                                ? Icons.videocam_outlined
                                : Icons.description_outlined),
                        size: 14,
                        color: AppColors.accentLight,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          rep.submittedMedia!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (rep.submittedMedia!.type == MediaType.pdf)
                        InkWell(
                          onTap: () => widget.onOpenPdf(rep.submittedMedia!),
                          child: const Text(
                            'View PDF',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentLight,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (rep.coachNote != null && rep.coachNote!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.bgHeader,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color.fromRGBO(145, 107, 96, 0.30),
                ),
              ),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    const TextSpan(
                      text: 'Sir Note: ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentLight,
                      ),
                    ),
                    TextSpan(text: rep.coachNote!),
                  ],
                ),
              ),
            ),
          ],
          if (rep.status == ReportStatus.submitted && !isReviewingThis) ...[
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () {
                sounds.playTap();
                _coachNoteCtrl.text = rep.coachNote ?? '';
                setState(() => _reviewingReportId = rep.id);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.cardSurface,
                foregroundColor: AppColors.textBright,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Mark Reviewed & Add Coach Note',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          if (isReviewingThis) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.borderWarm)),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _coachNoteCtrl,
                    maxLines: 2,
                    maxLength: 1000,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textBright,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: AppColors.bgHeader,
                      hintText:
                          'Add review feedback for customer (optional)...',
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: Color.fromRGBO(168, 144, 134, 0.60),
                      ),
                      contentPadding: const EdgeInsets.all(10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppColors.borderWarm),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () =>
                              setState(() => _reviewingReportId = null),
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.bgHeader,
                            foregroundColor: AppColors.textMuted,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            sounds.playChime();
                            backendService.reviewReport(
                              rep.id,
                              _coachNoteCtrl.text,
                            );
                            _coachNoteCtrl.clear();
                            setState(() => _reviewingReportId = null);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Confirm Review',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AssignReportModal extends StatefulWidget {
  final Contact contact;
  final String firstName;
  final VoidCallback onClose;

  const AssignReportModal({
    super.key,
    required this.contact,
    required this.firstName,
    required this.onClose,
  });

  @override
  State<AssignReportModal> createState() => _AssignReportModalState();
}

class _AssignReportModalState extends State<AssignReportModal> {
  final TextEditingController _assignTitleCtrl = TextEditingController();
  final TextEditingController _assignDescCtrl = TextEditingController();
  final TextEditingController _assignDeadlineCtrl =
      TextEditingController(text: 'Today, 06:00 PM');
  ReportCategory _assignCategory = ReportCategory.bca;
  String? _assignError;

  @override
  void dispose() {
    _assignTitleCtrl.dispose();
    _assignDescCtrl.dispose();
    _assignDeadlineCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.75)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 448,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.90,
                ),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.only(bottom: 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Assign Report to ${widget.firstName}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              InkWell(
                                onTap: widget.onClose,
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(
                                    color: Color.fromRGBO(56, 42, 40, 0.60),
                                    shape: BoxShape.circle,
                                  ),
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
                        const SizedBox(height: 14),
                        if (_assignError != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(69, 10, 10, 0.40),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color.fromRGBO(153, 27, 27, 0.40),
                              ),
                            ),
                            child: Text(
                              _assignError!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFFCA5A5),
                              ),
                            ),
                          ),
                        ],
                        const Text(
                          'Report Title *',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentLight,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _assignTitleCtrl,
                          maxLength: 160,
                          onChanged: (_) {
                            if (_assignError != null) {
                              setState(() => _assignError = null);
                            }
                          },
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: AppColors.cardSurface,
                            hintText: 'e.g. Morning BCA Check-In',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color.fromRGBO(96, 67, 61, 0.60),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Category',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  DropdownButtonFormField<ReportCategory>(
                                    value: _assignCategory,
                                    dropdownColor: AppColors.cardSurface,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: AppColors.cardSurface,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color:
                                              Color.fromRGBO(96, 67, 61, 0.60),
                                        ),
                                      ),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                        value: ReportCategory.bca,
                                        child: Text('BCA Report'),
                                      ),
                                      DropdownMenuItem(
                                        value: ReportCategory.lunch,
                                        child: Text('Nutrition Log'),
                                      ),
                                      DropdownMenuItem(
                                        value: ReportCategory.walking,
                                        child: Text('Walking Update'),
                                      ),
                                      DropdownMenuItem(
                                        value: ReportCategory.water,
                                        child: Text('Hydration Check'),
                                      ),
                                      DropdownMenuItem(
                                        value: ReportCategory.vitals,
                                        child: Text('Medical / Notes'),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _assignCategory = val);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Deadline',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  TextField(
                                    controller: _assignDeadlineCtrl,
                                    maxLength: 80,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      filled: true,
                                      fillColor: AppColors.cardSurface,
                                      hintText: 'Today, 06:00 PM',
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color:
                                              Color.fromRGBO(96, 67, 61, 0.60),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Instructions',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentLight,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _assignDescCtrl,
                          maxLines: 2,
                          maxLength: 1000,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: AppColors.cardSurface,
                            hintText: 'Instructions or metrics to include...',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color.fromRGBO(96, 67, 61, 0.60),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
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
                                child: TextButton(
                                  onPressed: widget.onClose,
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xFF2A201F),
                                    foregroundColor: AppColors.accentLight,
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
                                child: ElevatedButton(
                                  onPressed: () {
                                    final title = _assignTitleCtrl.text.trim();
                                    if (title.isEmpty) {
                                      setState(
                                        () => _assignError =
                                            'Please enter a report title.',
                                      );
                                      return;
                                    }
                                    sounds.playChime();
                                    final desc = _assignDescCtrl.text.trim();
                                    final deadline =
                                        _assignDeadlineCtrl.text.trim();
                                    backendService.assignReport(
                                      customerUid: widget.contact.uid ??
                                          widget.contact.id,
                                      title: title,
                                      category: _assignCategory,
                                      description: desc.isNotEmpty
                                          ? desc
                                          : 'Assigned for ${widget.contact.savedName}',
                                      deadlineTime: deadline.isNotEmpty
                                          ? deadline
                                          : 'Today, 06:00 PM',
                                    );
                                    widget.onClose();
                                  },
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
                                  child: const Text(
                                    'Assign Report',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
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
        ],
      ),
    );
  }
}

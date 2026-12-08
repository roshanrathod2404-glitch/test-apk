part of 'backend_service.dart';

extension BackendRemindersReportsExtension on SmartFitBackendService {
  // =========================================================================
  // ADMIN REMINDERS
  // =========================================================================

  List<WellnessReminder> getReminders() =>
      List<WellnessReminder>.from(_reminders);

  void toggleReminder(String id) {
    if (_role != AppUserRole.admin) return;
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final nextEnabled = !_reminders[idx].isEnabled;
    _reminders[idx] = _reminders[idx].copyWith(isEnabled: nextEnabled);
    _notify();

    _guardWrite(
      _db.collection('adminReminders').doc(id).update({
        'isEnabled': nextEnabled,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      'adminReminders/$id',
    );
  }

  WellnessReminder addReminder({
    required String title,
    required ReminderCategory category,
    required String time,
    required ReminderPeriod period,
    required List<String> repeatDays,
    bool isEnabled = true,
    String? notes,
  }) {
    final uid = _firebaseUid;
    if (_role != AppUserRole.admin || uid == null) {
      throw Exception('Only administrators can create reminders.');
    }
    final id = _sanitizeId(
      'rem_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(4)}',
      'rem',
    );
    final trimmedTitle = title.trim();
    final safeTitle = _clampString(
      trimmedTitle.isNotEmpty ? trimmedTitle : 'Reminder',
      140,
    );
    final safeNotes = _clampString(notes ?? '', 400, true);
    final safeDays =
        repeatDays.take(7).map((d) => _clampString(d, 16)).toList();

    final created = WellnessReminder(
      id: id,
      title: safeTitle,
      category: category,
      time: _clampString(time, 16),
      period: period,
      repeatDays: safeDays,
      isEnabled: isEnabled,
      notes: safeNotes,
    );
    _reminders = [created, ..._reminders];
    _notify();

    _guardWrite(
      _db.collection('adminReminders').doc(id).set({
        'id': id,
        'ownerUid': uid,
        'title': created.title,
        'category': created.category.value,
        'time': created.time,
        'period': created.period.value,
        'repeatDays': created.repeatDays,
        'isEnabled': created.isEnabled,
        'notes': created.notes ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.create,
      'adminReminders/$id',
    );

    return created;
  }

  void deleteReminder(String id) {
    _reminders = _reminders.where((r) => r.id != id).toList();
    _notify();

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('adminReminders').doc(id).delete(),
        OperationType.delete,
        'adminReminders/$id',
      );
    }
  }

  // =========================================================================
  // REPORTS (ASSIGNED + SELF-SUBMITTED, REAL-TIME SYNC TO ADMIN)
  // =========================================================================

  List<AssignedReport> getAssignedReports() =>
      List<AssignedReport>.from(_assignedReports);

  List<AssignedReport> getReportsForContact(String contactId) {
    final filtered = _assignedReports
        .where((r) =>
            r.customerUid == contactId || r.submittedByContactId == contactId)
        .toList();
    filtered.sort(
      (a, b) => (b.submittedTimestamp ?? 0).compareTo(a.submittedTimestamp ?? 0),
    );
    return filtered;
  }

  AssignedReport? submitReport(
    String reportId,
    String submissionValue, {
    String? attachmentName,
    ReportMediaPayload? mediaPayload,
  }) {
    final idx = _assignedReports.indexWhere((r) => r.id == reportId);
    final uid = _firebaseUid;
    if (idx == -1 || uid == null) return null;
    if (!checkRateLimit('submitReport', uid, 15, 60000)) {
      throw Exception('Please wait a moment before submitting another report.');
    }

    final report = _assignedReports[idx];
    final noteText = sanitizeText(submissionValue.trim(), 2000, true);
    final displayAttachment =
        sanitizeText(mediaPayload?.name ?? attachmentName ?? '', 200);
    final submittedAtStr = _formatNowTime();
    final submittedMs = DateTime.now().millisecondsSinceEpoch;
    final finalValue = _clampString(
      noteText.isNotEmpty
          ? noteText
          : (displayAttachment.isNotEmpty
              ? 'Uploaded $displayAttachment'
              : 'Submitted'),
      2000,
      true,
    );

    SharedMedia? sharedMedia;
    if (mediaPayload != null) {
      final safeUrl = sanitizeMediaUrl(
        mediaPayload.url,
        this._mediaTypeToUrlContext(mediaPayload.type),
      );
      sharedMedia = SharedMedia(
        id: 'rep_med_$submittedMs',
        chatId: 'c_admin',
        senderId: 'me',
        type: mediaPayload.type,
        url: safeUrl,
        name:
            displayAttachment.isNotEmpty ? displayAttachment : 'Attachment',
        size: sanitizeText(mediaPayload.size, 40),
        timestamp: submittedAtStr,
      );
    }

    final updatedReport = report.copyWith(
      status: ReportStatus.submitted,
      submittedAt: submittedAtStr,
      submittedTimestamp: submittedMs,
      submittedByContactId: uid,
      submittedByName: _user.name,
      submittedByEmail: _user.email,
      submittedMedia: sharedMedia,
      valueSubmitted: finalValue,
      attachmentName:
          displayAttachment.isNotEmpty ? displayAttachment : report.attachmentName,
    );
    _assignedReports[idx] = updatedReport;
    _notify();

    final fsUpdate = <String, dynamic>{
      'status': 'submitted',
      'submittedAt': _clampString(submittedAtStr, 60),
      'submittedTimestamp': submittedMs,
      'valueSubmitted': finalValue,
      'attachmentName': _clampString(displayAttachment, 200),
      'submittedByName': _clampString(_user.name, 120),
      'submittedByEmail': _clampString(_user.email, 160),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (sharedMedia != null) {
      fsUpdate['submittedMedia'] =
          this._serializeMediaForFirestore(sharedMedia, 'rep_$reportId');
    }

    _guardWrite(
      _db.collection('reports').doc(reportId).update(fsUpdate),
      OperationType.update,
      'reports/$reportId',
    );

    final summaryText = noteText.isNotEmpty
        ? 'Report Submitted · ${report.title}\n$noteText'
        : 'Report Submitted · ${report.title}';
    this.sendMessage('c_admin', summaryText, media: sharedMedia);

    return updatedReport;
  }

  AssignedReport? createSelfReport({
    required ReportCategory category,
    required String title,
    String? description,
    required String valueSubmitted,
    String? attachmentName,
    ReportMediaPayload? mediaPayload,
  }) {
    final uid = _firebaseUid;
    if (uid == null) return null;
    if (!checkRateLimit('submitReport', uid, 15, 60000)) {
      throw Exception('Please wait a moment before submitting another report.');
    }

    final reportId = _sanitizeId(
      'rep_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(4)}',
      'rep',
    );
    final nowTime = _formatNowTime();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final trimmedTitle = title.trim();
    final safeTitle = _clampString(
      trimmedTitle.isNotEmpty ? trimmedTitle : 'Wellness Check-In',
      160,
    );
    final safeDesc = _clampString((description ?? '').trim(), 1000, true);
    final noteText = sanitizeText(valueSubmitted.trim(), 2000, true);
    final displayAttachment = sanitizeText(
      mediaPayload?.name ?? attachmentName ?? '',
      200,
    );
    final finalValue = _clampString(
      noteText.isNotEmpty
          ? noteText
          : (displayAttachment.isNotEmpty
              ? 'Uploaded $displayAttachment'
              : 'Submitted'),
      2000,
      true,
    );

    SharedMedia? sharedMedia;
    if (mediaPayload != null) {
      final safeUrl = sanitizeMediaUrl(
        mediaPayload.url,
        this._mediaTypeToUrlContext(mediaPayload.type),
      );
      sharedMedia = SharedMedia(
        id: 'rep_med_$nowMs',
        chatId: 'c_admin',
        senderId: 'me',
        type: mediaPayload.type,
        url: safeUrl,
        name:
            displayAttachment.isNotEmpty ? displayAttachment : 'Attachment',
        size: sanitizeText(mediaPayload.size, 40),
        timestamp: nowTime,
      );
    }

    final created = AssignedReport(
      id: reportId,
      customerUid: uid,
      title: safeTitle,
      category: category,
      description: safeDesc,
      assignedBy: _user.name.isNotEmpty ? _user.name : 'Self Check-In',
      assignedCoachId: 'c_admin',
      deadlineTime: nowTime,
      deadlineDate: getTodayDateKey(),
      repeatInterval: '',
      isRepeatingReminder: false,
      status: ReportStatus.submitted,
      submittedAt: nowTime,
      submittedTimestamp: nowMs,
      valueSubmitted: finalValue,
      attachmentName: displayAttachment.isNotEmpty ? displayAttachment : null,
      submittedByContactId: uid,
      submittedByName: _user.name,
      submittedByEmail: _user.email,
      submittedMedia: sharedMedia,
    );

    _assignedReports = [created, ..._assignedReports];
    _notify();

    final fsDoc = <String, dynamic>{
      'id': reportId,
      'customerUid': uid,
      'title': safeTitle,
      'category': category.value,
      'description': safeDesc,
      'assignedBy': _clampString(
        _user.name.isNotEmpty ? _user.name : 'Self Check-In',
        120,
      ),
      'assignedByUid': uid,
      'deadlineTime': nowTime,
      'deadlineDate': getTodayDateKey(),
      'repeatInterval': '',
      'isRepeatingReminder': false,
      'status': 'submitted',
      'submittedAt': nowTime,
      'submittedTimestamp': nowMs,
      'valueSubmitted': finalValue,
      'attachmentName': _clampString(displayAttachment, 200),
      'submittedByName':
          _clampString(_user.name.isNotEmpty ? _user.name : 'Member', 120),
      'submittedByEmail': _clampString(_user.email, 160),
      'coachNote': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (sharedMedia != null) {
      fsDoc['submittedMedia'] =
          this._serializeMediaForFirestore(sharedMedia, 'rep_$reportId');
    }

    _guardWrite(
      _db.collection('reports').doc(reportId).set(fsDoc),
      OperationType.create,
      'reports/$reportId',
    );

    final summaryText = noteText.isNotEmpty
        ? 'Report Submitted · $safeTitle\n$noteText'
        : 'Report Submitted · $safeTitle';
    this.sendMessage('c_admin', summaryText, media: sharedMedia);

    return created;
  }

  AssignedReport? assignReport({
    required String customerUid,
    required String title,
    required ReportCategory category,
    required String description,
    required String deadlineTime,
    String? deadlineDate,
    String? repeatInterval,
    bool isRepeatingReminder = false,
  }) {
    final uid = _firebaseUid;
    if (_role != AppUserRole.admin || uid == null) return null;

    final reportId = _sanitizeId(
      'rep_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(4)}',
      'rep',
    );
    final trimmedTitle = title.trim();
    final safeTitle = _clampString(
      trimmedTitle.isNotEmpty ? trimmedTitle : 'Wellness Check-In',
      160,
    );
    final safeDesc = _clampString(description.trim(), 1000);
    final trimmedDeadline = deadlineTime.trim();
    final safeDeadlineTime = _clampString(
      trimmedDeadline.isNotEmpty ? trimmedDeadline : 'Today, 06:00 PM',
      80,
    );
    final safeDeadlineDate =
        _clampString(deadlineDate ?? getTodayDateKey(), 40);
    final safeRepeat = _clampString((repeatInterval ?? '').trim(), 120);

    final created = AssignedReport(
      id: reportId,
      customerUid: customerUid,
      title: safeTitle,
      category: category,
      description: safeDesc,
      assignedBy: _user.name.isNotEmpty ? _user.name : 'Sir',
      assignedCoachId: 'c_admin',
      deadlineTime: safeDeadlineTime,
      deadlineDate: safeDeadlineDate,
      repeatInterval: safeRepeat,
      isRepeatingReminder: isRepeatingReminder,
      status: ReportStatus.pending,
      submittedByContactId: customerUid,
    );

    _assignedReports = [created, ..._assignedReports];
    _notify();

    _guardWrite(
      _db.collection('reports').doc(reportId).set({
        'id': reportId,
        'customerUid': customerUid,
        'title': safeTitle,
        'category': category.value,
        'description': safeDesc,
        'assignedBy':
            _clampString(_user.name.isNotEmpty ? _user.name : 'Sir', 120),
        'assignedByUid': uid,
        'deadlineTime': safeDeadlineTime,
        'deadlineDate': safeDeadlineDate,
        'repeatInterval': safeRepeat,
        'isRepeatingReminder': isRepeatingReminder,
        'status': 'pending',
        'submittedAt': '',
        'submittedTimestamp': 0,
        'valueSubmitted': '',
        'attachmentName': '',
        'submittedByName': '',
        'submittedByEmail': '',
        'coachNote': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.create,
      'reports/$reportId',
    );

    this.sendMessage(
      customerUid,
      '📋 New Report Assigned · $safeTitle (Due: $safeDeadlineTime)',
    );

    return created;
  }

  void reviewReport(String reportId, String coachNote) {
    if (_role != AppUserRole.admin) return;
    final idx = _assignedReports.indexWhere((r) => r.id == reportId);
    if (idx == -1) return;
    final safeNote = _clampString(coachNote.trim(), 1000);
    _assignedReports[idx] = _assignedReports[idx].copyWith(
      status: ReportStatus.reviewed,
      coachNote: safeNote,
    );
    _notify();

    _guardWrite(
      _db.collection('reports').doc(reportId).update({
        'status': 'reviewed',
        'coachNote': safeNote,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      'reports/$reportId',
    );
  }

  void deleteReport(String reportId) {
    if (_role != AppUserRole.admin) return;
    _assignedReports =
        _assignedReports.where((r) => r.id != reportId).toList();
    _notify();

    _guardWrite(
      _db.collection('reports').doc(reportId).delete(),
      OperationType.delete,
      'reports/$reportId',
    );
  }
}

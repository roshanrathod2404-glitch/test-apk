part of 'backend_service.dart';

extension BackendScreenTimeExtension on SmartFitBackendService {
  // =========================================================================
  // REAL MEASURED SCREEN TIME TRACKING (STANDARD USER)
  // =========================================================================

  UserScreenTimeState getScreenTimeState() {
    final todayKey = getTodayDateKey();
    if (_screenTime.dateKey != todayKey) {
      _screenTime = createEmptyScreenTime();
    }
    return _screenTime;
  }

  UserScreenTimeState incrementScreenTime(
    String section, [
    int seconds = 1,
  ]) {
    final todayKey = getTodayDateKey();
    if (_screenTime.dateKey != todayKey) {
      _screenTime = createEmptyScreenTime();
    }

    final inc = seconds < 0 ? 0 : seconds;
    final b = _screenTime.breakdownSeconds;
    final nextBreakdown = ScreenTimeBreakdown(
      dashboard: section == 'dashboard'
          ? (b.dashboard + inc).clamp(0, 86400)
          : b.dashboard,
      reports: section == 'reports'
          ? (b.reports + inc).clamp(0, 86400)
          : b.reports,
      chat: section == 'chat' ? (b.chat + inc).clamp(0, 86400) : b.chat,
    );

    _screenTime = _screenTime.copyWith(
      totalSecondsToday: (_screenTime.totalSecondsToday + inc).clamp(0, 86400),
      breakdownSeconds: nextBreakdown,
    );

    _dirtyScreenTime = true;
    _scheduleScreenTimeFlush();
    _notify();
    return getScreenTimeState();
  }

  UserScreenTimeState updateScreenTimeConfig({
    int? dailyLimitMinutes,
    int? dailyScreenGoalMinutes,
    bool? focusReminderEnabled,
  }) {
    _screenTime = _screenTime.copyWith(
      dailyLimitMinutes: dailyLimitMinutes?.clamp(5, 1440),
      dailyScreenGoalMinutes: dailyScreenGoalMinutes?.clamp(5, 1440),
      focusReminderEnabled: focusReminderEnabled,
    );

    _dirtyScreenTime = true;
    unawaited(_flushScreenTimeToFirestore());
    _notify();
    return getScreenTimeState();
  }

  void _scheduleScreenTimeFlush() {
    if (_screenTimeSaveTimer != null) return;
    _screenTimeSaveTimer = Timer(const Duration(seconds: 10), () {
      _screenTimeSaveTimer = null;
      unawaited(_flushScreenTimeToFirestore());
    });
  }

  Future<void> _flushScreenTimeToFirestore() async {
    final uid = _firebaseUid;
    if (uid == null || !_userDocReady || _role != AppUserRole.standard) {
      return;
    }
    final dateKey = _screenTime.dateKey.isNotEmpty
        ? _screenTime.dateKey
        : getTodayDateKey();
    _dirtyScreenTime = false;

    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('screenTime')
        .doc(dateKey);

    final mutableFields = <String, dynamic>{
      'totalSecondsToday': _screenTime.totalSecondsToday.clamp(0, 86400),
      'dailyLimitMinutes': _screenTime.dailyLimitMinutes.clamp(5, 1440),
      'dailyScreenGoalMinutes':
          _screenTime.dailyScreenGoalMinutes.clamp(5, 1440),
      'focusReminderEnabled': _screenTime.focusReminderEnabled,
      'dashboardSeconds':
          _screenTime.breakdownSeconds.dashboard.clamp(0, 86400),
      'reportsSeconds': _screenTime.breakdownSeconds.reports.clamp(0, 86400),
      'chatSeconds': _screenTime.breakdownSeconds.chat.clamp(0, 86400),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (_screenTimeDocExists) {
        await ref.update(mutableFields);
      } else {
        await ref.set({
          'dateKey': dateKey,
          'uid': uid,
          ...mutableFields,
        });
        _screenTimeDocExists = true;
      }
    } catch (err) {
      firebaseService.handleFirestoreError(
        err,
        OperationType.write,
        'users/$uid/screenTime/$dateKey',
      );
    }
  }
}

part of 'backend_service.dart';

extension BackendPresenceTypingExtension on SmartFitBackendService {
  // =========================================================================
  // ADMIN PRESENCE & STATUS
  // =========================================================================

  AdminActivityState getAdminActivity() {
    return AdminActivityState(
      isOnline: _coachProfile.isOnline,
      lastActiveAt: _coachProfile.lastActiveAt,
    );
  }

  void setAdminOnline() {
    if (_firebaseUid == null || _role != AppUserRole.admin) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _coachProfile = _coachProfile.copyWith(isOnline: true, lastActiveAt: now);
    _db.collection('coachProfile').doc('primary').update({
      'isOnline': true,
      'lastActiveAt': now,
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((_) {
      // Non-fatal heartbeat
    });
  }

  Future<void> setAdminOffline() async {
    if (_firebaseUid == null || _role != AppUserRole.admin) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _coachProfile = _coachProfile.copyWith(isOnline: false, lastActiveAt: now);
    try {
      await _db.collection('coachProfile').doc('primary').update({
        'isOnline': false,
        'lastActiveAt': now,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Ignore offline transition error during unload
    }
  }

  void setCustomerOnline() {
    final uid = _firebaseUid;
    if (uid == null || _role != AppUserRole.standard || !_customerDocReady) {
      return;
    }
    if (_contacts.isNotEmpty && _contacts[0].isBlocked) return;
    if (_contacts.isNotEmpty) {
      _contacts[0] = _contacts[0].copyWith(
        isOnline: true,
        lastSeen: 'Active now',
      );
    }
    _db.collection('customers').doc(uid).update({
      'isOnline': true,
      'lastSeen': 'Active now',
      'updatedAt': FieldValue.serverTimestamp(),
    }).catchError((_) {
      // Non-fatal presence heartbeat
    });
  }

  Future<void> setCustomerOffline() async {
    final uid = _firebaseUid;
    if (uid == null || _role != AppUserRole.standard || !_customerDocReady) {
      return;
    }
    if (_contacts.isNotEmpty && _contacts[0].isBlocked) return;
    final lastSeen = _formatNowTime();
    if (_contacts.isNotEmpty) {
      _contacts[0] = _contacts[0].copyWith(
        isOnline: false,
        lastSeen: lastSeen,
      );
    }
    try {
      await _db.collection('customers').doc(uid).update({
        'isOnline': false,
        'lastSeen': lastSeen,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Ignore offline transition error during unload
    }
  }

  // =========================================================================
  // ACTIVE CHAT & UNREAD COUNTERS
  // =========================================================================

  void setActiveChat(String? chatId) {
    final prevChatId = _currentlyActiveChatId;
    if (prevChatId != null && prevChatId != chatId) {
      setTypingState(prevChatId, false);
    }
    if (chatId == null) {
      clearAllTypingStates();
    }
    _currentlyActiveChatId = chatId;
    if (chatId != null && chatId.isNotEmpty) {
      markChatAsRead(chatId);
    }
  }

  // =========================================================================
  // REAL-TIME TYPING INDICATORS (FIRESTORE)
  // =========================================================================

  bool isContactTyping(String contactId, [int? nowMs]) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (contactId == 'c_admin') {
      return isCoachTyping(now);
    }
    final idx = _contacts.indexWhere((c) => c.id == contactId);
    if (idx == -1) return false;
    final c = _contacts[idx];
    if (c.isBlocked || !c.isUserTyping) return false;
    return c.userTypingAt > 0 &&
        (now - c.userTypingAt) < SmartFitBackendService._kTypingStaleCutoffMs;
  }

  bool isCoachTyping([int? nowMs]) {
    if (_role != AppUserRole.standard || _contacts.isEmpty) return false;
    final c = _contacts[0];
    if (c.isBlocked || !c.isAdminTyping) return false;
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return c.adminTypingAt > 0 &&
        (now - c.adminTypingAt) < SmartFitBackendService._kTypingStaleCutoffMs;
  }

  void setTypingState(String chatId, bool isTyping) {
    final uid = _firebaseUid;
    if (uid == null || uid.isEmpty || chatId.isEmpty) return;

    final isStandardAdminChat =
        _role == AppUserRole.standard && chatId == 'c_admin';
    if (_role == AppUserRole.standard && !isStandardAdminChat) return;

    final isGroup =
        _role == AppUserRole.admin && _groups.any((g) => g.id == chatId);
    if (isGroup) return;

    final targetDocChatId =
        isStandardAdminChat ? uid : _sanitizeId(chatId, 'c');
    if (targetDocChatId.isEmpty) return;

    if (isStandardAdminChat && !_customerDocReady) return;

    final contactIdx = isStandardAdminChat
        ? (_contacts.isNotEmpty ? 0 : -1)
        : _contacts.indexWhere((c) => c.id == targetDocChatId);
    if (contactIdx == -1) return;
    if (_contacts[contactIdx].isBlocked) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final wasActive = _localTypingActive[targetDocChatId] == true;

    if (!isTyping) {
      _typingIdleTimers.remove(targetDocChatId)?.cancel();
      if (!wasActive) return;
      _localTypingActive[targetDocChatId] = false;
      _lastTypingWriteMs.remove(targetDocChatId);
      _writeTypingUpdate(targetDocChatId, false, 0);
      return;
    }

    _typingIdleTimers[targetDocChatId]?.cancel();
    _typingIdleTimers[targetDocChatId] = Timer(
      const Duration(
        milliseconds: SmartFitBackendService._kTypingIdleClearMs,
      ),
      () {
        _typingIdleTimers.remove(targetDocChatId);
        if (_localTypingActive[targetDocChatId] == true) {
          _localTypingActive[targetDocChatId] = false;
          _lastTypingWriteMs.remove(targetDocChatId);
          _writeTypingUpdate(targetDocChatId, false, 0);
        }
      },
    );

    final lastWrite = _lastTypingWriteMs[targetDocChatId] ?? 0;
    if (!wasActive ||
        (nowMs - lastWrite) >= SmartFitBackendService._kTypingThrottleMs) {
      _localTypingActive[targetDocChatId] = true;
      _lastTypingWriteMs[targetDocChatId] = nowMs;
      _writeTypingUpdate(targetDocChatId, true, nowMs);
    }
  }

  void clearAllTypingStates() {
    for (final timer in _typingIdleTimers.values) {
      timer.cancel();
    }
    _typingIdleTimers.clear();
    final activeIds = _localTypingActive.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    _localTypingActive.clear();
    _lastTypingWriteMs.clear();
    for (final docChatId in activeIds) {
      _writeTypingUpdate(docChatId, false, 0);
    }
  }

  void _writeTypingUpdate(String targetDocChatId, bool isTyping, int typingAtMs) {
    if (_firebaseUid == null) return;
    final payload = _role == AppUserRole.admin
        ? <String, dynamic>{
            'adminTyping': isTyping,
            'adminTypingAt': typingAtMs,
            'updatedAt': FieldValue.serverTimestamp(),
          }
        : <String, dynamic>{
            'userTyping': isTyping,
            'userTypingAt': typingAtMs,
            'updatedAt': FieldValue.serverTimestamp(),
          };
    _db.collection('customers').doc(targetDocChatId).update(payload).catchError((_) {
      // Non-fatal real-time typing state write
    });
  }

  void _syncTypingExpiryWatcher() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final anyTyping = _role == AppUserRole.admin
        ? _contacts.any((c) => isContactTyping(c.id, now))
        : isCoachTyping(now);

    if (!anyTyping) {
      _typingExpiryTimer?.cancel();
      _typingExpiryTimer = null;
      return;
    }

    _typingExpiryTimer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) {
        final tickNow = DateTime.now().millisecondsSinceEpoch;
        final stillTyping = _role == AppUserRole.admin
            ? _contacts.any((c) => isContactTyping(c.id, tickNow))
            : isCoachTyping(tickNow);
        if (!stillTyping) {
          _typingExpiryTimer?.cancel();
          _typingExpiryTimer = null;
          _notify();
        }
      },
    );
  }

  bool _markIncomingMessagesAsRead(String docChatId) {
    final msgs = _customerMessagesMap[docChatId];
    if (msgs == null || msgs.isEmpty) return false;

    final toMark = <ChatMessage>[];
    final updatedList = List<ChatMessage>.from(msgs);
    bool changed = false;

    for (var i = 0; i < updatedList.length; i++) {
      final m = updatedList[i];
      if (m.senderId != 'me' &&
          m.senderId != 'system' &&
          m.status != MessageStatus.read &&
          !_markingReadMessageIds.contains(m.id)) {
        updatedList[i] = m.copyWith(status: MessageStatus.read);
        _markingReadMessageIds.add(m.id);
        toMark.add(m);
        changed = true;
      }
    }

    if (!changed) return false;
    _customerMessagesMap[docChatId] = updatedList;

    final chunk = toMark.length > 400
        ? toMark.sublist(toMark.length - 400)
        : toMark;
    final batch = _db.batch();
    final colRef = _db
        .collection('customers')
        .doc(docChatId)
        .collection('messages');
    for (final m in chunk) {
      batch.update(colRef.doc(m.id), {
        'status': 'read',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    batch.commit().then((_) {
      for (final m in toMark) {
        _markingReadMessageIds.remove(m.id);
      }
    }).catchError((Object _) {
      for (final m in toMark) {
        _markingReadMessageIds.remove(m.id);
      }
    });

    return true;
  }

  void markChatAsRead(String chatId) {
    final uid = _firebaseUid;
    if (uid == null) return;

    if (_role == AppUserRole.standard && chatId == 'c_admin') {
      if (_contacts.isEmpty || _contacts[0].isBlocked) return;
      var changed = false;
      if (_contacts[0].unreadCount > 0) {
        _contacts[0] = _contacts[0].copyWith(unreadCount: 0);
        changed = true;
        _guardWrite(
          _db.collection('customers').doc(uid).update({
            'unreadByUser': 0,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
          OperationType.update,
          'customers/$uid',
        );
      }
      if (_markIncomingMessagesAsRead(uid)) {
        changed = true;
      }
      if (changed) {
        _notify();
      }
      return;
    }

    if (_role == AppUserRole.admin) {
      final contactIdx = _contacts.indexWhere((c) => c.id == chatId);
      var changed = false;
      if (contactIdx != -1 && _contacts[contactIdx].unreadCount > 0) {
        _contacts[contactIdx] = _contacts[contactIdx].copyWith(unreadCount: 0);
        changed = true;
        _guardWrite(
          _db.collection('customers').doc(chatId).update({
            'unreadByAdmin': 0,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
          OperationType.update,
          'customers/$chatId',
        );
      }

      if (contactIdx != -1 && _markIncomingMessagesAsRead(chatId)) {
        changed = true;
      }

      final groupIdx = _groups.indexWhere((g) => g.id == chatId);
      if (groupIdx != -1 && _groups[groupIdx].unreadCount > 0) {
        _groups[groupIdx] = _groups[groupIdx].copyWith(unreadCount: 0);
        changed = true;
        _guardWrite(
          _db.collection('groups').doc(chatId).update({
            'unreadCount': 0,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
          OperationType.update,
          'groups/$chatId',
        );
      }

      if (changed) {
        _notify();
      }
    }
  }

  void markAllAsRead() {
    if (_firebaseUid == null || _role != AppUserRole.admin) return;
    bool changed = false;
    final batch = _db.batch();

    for (var i = 0; i < _contacts.length; i++) {
      final contact = _contacts[i];
      if (contact.unreadCount > 0) {
        _contacts[i] = contact.copyWith(unreadCount: 0);
        batch.update(_db.collection('customers').doc(contact.id), {
          'unreadByAdmin': 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        changed = true;
      }
    }

    for (var i = 0; i < _groups.length; i++) {
      final group = _groups[i];
      if (group.unreadCount > 0) {
        _groups[i] = group.copyWith(unreadCount: 0);
        batch.update(_db.collection('groups').doc(group.id), {
          'unreadCount': 0,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        changed = true;
      }
    }

    if (changed) {
      _notify();
      _guardWrite(batch.commit(), OperationType.write, 'markAllAsRead');
    }
  }
}

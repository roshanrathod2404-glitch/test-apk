part of 'backend_service.dart';

extension BackendChatsExtension on SmartFitBackendService {
  // =========================================================================
  // CONTACTS & CUSTOMERS
  // =========================================================================

  List<Contact> getContacts() => List<Contact>.from(_contacts);

  Contact? getContactById(String id) {
    if (id == 'c_admin') {
      final myThread = _contacts.isNotEmpty ? _contacts[0] : null;
      return Contact(
        id: 'c_admin',
        uid: _coachProfile.uid.isNotEmpty ? _coachProfile.uid : 'coach',
        savedName: _coachProfile.displayName.isNotEmpty
            ? _coachProfile.displayName
            : 'Sir',
        actualName: _coachProfile.actualName.isNotEmpty
            ? _coachProfile.actualName
            : 'SmartFit Coach',
        phone: _coachProfile.phone,
        email: '',
        avatar: _coachProfile.photoURL,
        bio: '',
        isBlocked: myThread?.isBlocked ?? false,
        isOnline: _coachProfile.isOnline,
        lastSeen: formatAdminLastSeen(this.getAdminActivity()),
        unreadCount: myThread?.unreadCount ?? 0,
        lastMessage: myThread?.lastMessage ?? '',
        lastMessageTime: myThread?.lastMessageTime ?? '',
        disappearingConfig: myThread?.disappearingConfig,
        isUserTyping: myThread?.isUserTyping ?? false,
        userTypingAt: myThread?.userTypingAt ?? 0,
        isAdminTyping: myThread?.isAdminTyping ?? false,
        adminTypingAt: myThread?.adminTypingAt ?? 0,
      );
    }
    for (final c in _contacts) {
      if (c.id == id) return c;
    }
    return null;
  }

  Contact addContact({
    required String savedName,
    String? actualName,
    required String phone,
    String? email,
    String? avatar,
    String? bio,
    bool isCustomer = false,
  }) {
    if (_role != AppUserRole.admin) {
      throw Exception('Only administrators can create contacts.');
    }
    final newId = _sanitizeId(
      'man_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(4)}',
      'man',
    );
    final trimmedSaved = savedName.trim();
    final safeSavedName =
        _clampString(trimmedSaved.isNotEmpty ? trimmedSaved : 'New Contact', 120);
    final trimmedActual = (actualName ?? '').trim();
    final safeActualName = _clampString(
      trimmedActual.isNotEmpty ? trimmedActual : safeSavedName,
      120,
    );
    final nowTime = _formatNowTime();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    final newContact = Contact(
      id: newId,
      uid: newId,
      savedName: safeSavedName,
      actualName: safeActualName,
      phone: sanitizePhone(phone),
      email: _clampString((email ?? '').trim(), 160),
      avatar: _clampString(
        sanitizeMediaUrl(avatar ?? '', MediaUrlContext.avatar),
        280000,
      ),
      bio: _clampString((bio ?? '').trim(), 400, true),
      isBlocked: false,
      isPinned: false,
      pinnedAt: 0,
      lastSeen: 'Offline',
      isOnline: false,
      unreadCount: 0,
      lastMessage: 'Tap to start conversation',
      lastMessageTime: nowTime,
      lastActivityAt: nowMs,
      isCustomer: isCustomer,
    );

    _contacts = [newContact, ..._contacts];
    _notify();

    _guardWrite(
      _db.collection('customers').doc(newId).set({
        'id': newId,
        'uid': newId,
        'savedName': newContact.savedName,
        'actualName': newContact.actualName,
        'phone': newContact.phone,
        'email': newContact.email,
        'avatar': newContact.avatar,
        'bio': newContact.bio,
        'isCustomer': newContact.isCustomer == true,
        'isBlocked': false,
        'isPinned': false,
        'pinnedAt': 0,
        'isOnline': false,
        'lastSeen': newContact.lastSeen,
        'lastMessage': newContact.lastMessage,
        'lastMessageTime': nowTime,
        'lastActivityAt': nowMs,
        'unreadByAdmin': 0,
        'unreadByUser': 0,
        'disappearingEnabled': false,
        'disappearingSeconds': 0,
        'disappearingLabel': 'Off',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.create,
      'customers/$newId',
    );

    return newContact;
  }

  void updateContact(
    String contactId, {
    String? savedName,
    String? actualName,
    String? phone,
    String? email,
    String? avatar,
    String? bio,
    bool? isCustomer,
    bool? isBlocked,
    bool? isPinned,
    int? pinnedAt,
  }) {
    if (_role != AppUserRole.admin) return;
    final index = _contacts.indexWhere((c) => c.id == contactId);
    if (index == -1) return;

    final safeSavedName =
        savedName != null ? _clampString(savedName, 120) : null;
    final safeActualName =
        actualName != null ? _clampString(actualName, 120) : null;
    final safePhone = phone != null ? sanitizePhone(phone) : null;
    final safeEmail = email != null ? _clampString(email, 160) : null;
    final safeBio = bio != null ? _clampString(bio, 400, true) : null;
    final safeAvatar = avatar != null
        ? _clampString(
            sanitizeMediaUrl(avatar, MediaUrlContext.avatar),
            280000,
          )
        : null;

    _contacts[index] = _contacts[index].copyWith(
      savedName: safeSavedName,
      actualName: safeActualName,
      phone: safePhone,
      email: safeEmail,
      avatar: safeAvatar,
      bio: safeBio,
      isCustomer: isCustomer,
      isBlocked: isBlocked,
      isPinned: isPinned,
      pinnedAt: pinnedAt,
    );
    _notify();

    final payload = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (safeSavedName != null) payload['savedName'] = safeSavedName;
    if (safeActualName != null) payload['actualName'] = safeActualName;
    if (safePhone != null) payload['phone'] = safePhone;
    if (safeEmail != null) payload['email'] = safeEmail;
    if (safeAvatar != null) payload['avatar'] = safeAvatar;
    if (safeBio != null) payload['bio'] = safeBio;
    if (isCustomer != null) payload['isCustomer'] = isCustomer;
    if (isBlocked != null) payload['isBlocked'] = isBlocked;
    if (isPinned != null) payload['isPinned'] = isPinned;
    if (pinnedAt != null) payload['pinnedAt'] = pinnedAt;

    _guardWrite(
      _db.collection('customers').doc(contactId).update(payload),
      OperationType.update,
      'customers/$contactId',
    );
  }

  bool toggleBlockContact(String contactId) {
    final idx = _contacts.indexWhere((c) => c.id == contactId);
    if (idx == -1) return false;
    final nextBlocked = !_contacts[idx].isBlocked;
    _contacts[idx] = _contacts[idx].copyWith(isBlocked: nextBlocked);
    _notify();

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('customers').doc(contactId).update({
          'isBlocked': nextBlocked,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        OperationType.update,
        'customers/$contactId',
      );
    }
    return nextBlocked;
  }

  void unblockContact(String contactId) {
    final idx = _contacts.indexWhere((c) => c.id == contactId);
    if (idx == -1) return;
    _contacts[idx] = _contacts[idx].copyWith(isBlocked: false);
    _notify();

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('customers').doc(contactId).update({
          'isBlocked': false,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        OperationType.update,
        'customers/$contactId',
      );
    }
  }

  bool toggleContactCustomer(String contactId) {
    final idx = _contacts.indexWhere((c) => c.id == contactId);
    if (idx == -1) return false;
    final nextCustomer = !(_contacts[idx].isCustomer == true);
    _contacts[idx] = _contacts[idx].copyWith(isCustomer: nextCustomer);
    _notify();

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('customers').doc(contactId).update({
          'isCustomer': nextCustomer,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        OperationType.update,
        'customers/$contactId',
      );
    }
    return nextCustomer;
  }

  bool togglePinContact(String contactId) {
    final idx = _contacts.indexWhere((c) => c.id == contactId);
    if (idx == -1) return false;
    final nextPinned = !(_contacts[idx].isPinned == true);
    final nextPinnedAt =
        nextPinned ? DateTime.now().millisecondsSinceEpoch : 0;
    _contacts[idx] = _contacts[idx].copyWith(
      isPinned: nextPinned,
      pinnedAt: nextPinnedAt > 0 ? nextPinnedAt : 0,
    );
    _notify();

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('customers').doc(contactId).update({
          'isPinned': nextPinned,
          'pinnedAt': nextPinnedAt,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        OperationType.update,
        'customers/$contactId',
      );
    }
    return nextPinned;
  }

  // =========================================================================
  // GROUPS (ADMIN ONLY)
  // =========================================================================

  List<ChatGroup> getGroups() => List<ChatGroup>.from(_groups);

  ChatGroup? getGroupById(String id) {
    for (final g in _groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  ChatGroup createGroup(
    String name,
    String description,
    List<String> memberIds,
  ) {
    final groupId = _sanitizeId(
      'g_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(4)}',
      'g',
    );
    final trimmedName = name.trim();
    final safeName = _clampString(
      trimmedName.isNotEmpty ? trimmedName : 'Wellness Group',
      120,
    );
    final safeDesc = _clampString(description.trim(), 500);
    final uid = _firebaseUid ?? 'admin';
    final uniqueContactIds =
        memberIds.where((id) => id.isNotEmpty).toSet().toList();
    final allMemberIds = <String>{uid, ...uniqueContactIds}.toList();

    final nowTime = _formatNowTime();
    final newGroup = ChatGroup(
      id: groupId,
      name: safeName,
      description: safeDesc,
      avatar: '',
      memberIds: allMemberIds,
      createdBy: uid,
      createdAt: getTodayDateKey(),
      unreadCount: 0,
      lastMessage: 'Group created',
      lastMessageTime: nowTime,
    );

    _groupMembersCache[groupId] = allMemberIds;
    _groups = [newGroup, ..._groups];
    _notify();

    if (_role == AppUserRole.admin && _firebaseUid != null) {
      final adminUid = _firebaseUid!;
      unawaited(() async {
        try {
          final groupRef = _db.collection('groups').doc(groupId);
          await groupRef.set({
            'id': groupId,
            'name': safeName,
            'description': safeDesc,
            'avatar': '',
            'createdByUid': adminUid,
            'memberCount': allMemberIds.length,
            'unreadCount': 0,
            'lastMessage': 'Group created',
            'lastMessageTime': nowTime,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          final batch = _db.batch();
          batch.set(groupRef.collection('members').doc(adminUid), {
            'id': adminUid,
            'groupId': groupId,
            'contactId': adminUid,
            'name': _clampString(
              _user.name.isNotEmpty ? _user.name : 'Sir',
              120,
            ),
            'addedByUid': adminUid,
            'createdAt': FieldValue.serverTimestamp(),
          });

          for (final cid in uniqueContactIds) {
            final c = getContactById(cid);
            batch.set(groupRef.collection('members').doc(cid), {
              'id': cid,
              'groupId': groupId,
              'contactId': cid,
              'name': _clampString(c?.savedName ?? 'Member', 120),
              'addedByUid': adminUid,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }

          final sysMsgId = _sanitizeId(
            'm_${DateTime.now().millisecondsSinceEpoch}_init',
            'm',
          );
          batch.set(groupRef.collection('messages').doc(sysMsgId), {
            'id': sysMsgId,
            'chatId': groupId,
            'senderUid': adminUid,
            'senderRole': 'system',
            'senderName': 'SmartFit',
            'text':
                'Created group "$safeName" with ${allMemberIds.length} member${allMemberIds.length == 1 ? '' : 's'}.',
            'timestamp': nowTime,
            'isStarred': false,
            'isPinned': false,
            'isDeletedForEveryone': false,
            'status': 'read',
            'expiresAt': 0,
            'isDisappearing': false,
            'hiddenForUids': const <String>[],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          await batch.commit();
        } catch (err) {
          firebaseService.handleFirestoreError(
            err,
            OperationType.create,
            'groups/$groupId',
          );
        }
      }());
    }

    return newGroup;
  }

  // =========================================================================
  // MESSAGES, DISAPPEARING & STARRED VAULT
  // =========================================================================

  void _purgeExpiredMessagesLocal() {
    final now = DateTime.now().millisecondsSinceEpoch;
    bool changed = false;

    for (final entry in _customerMessagesMap.entries.toList()) {
      final filtered = entry.value
          .where((m) => m.expiresAt == null || m.expiresAt! > now)
          .toList();
      if (filtered.length != entry.value.length) {
        _customerMessagesMap[entry.key] = filtered;
        changed = true;
      }
    }

    for (final entry in _groupMessagesMap.entries.toList()) {
      final filtered = entry.value
          .where((m) => m.expiresAt == null || m.expiresAt! > now)
          .toList();
      if (filtered.length != entry.value.length) {
        _groupMessagesMap[entry.key] = filtered;
        changed = true;
      }
    }

    if (changed) _notify();
  }

  void setContactDisappearingMessages(
    String contactId,
    bool enabled,
    int durationSeconds,
    String label,
  ) {
    final targetCustomerId =
        (contactId == 'c_admin' && _firebaseUid != null)
            ? _firebaseUid!
            : contactId;

    final idx = _role == AppUserRole.standard
        ? (_contacts.isNotEmpty ? 0 : -1)
        : _contacts.indexWhere((c) => c.id == targetCustomerId);
    if (idx == -1) return;

    final safeLabel = _clampString(enabled ? label : 'Off', 40);
    final safeDuration = enabled ? durationSeconds.clamp(0, 31536000) : 0;

    if (enabled) {
      _contacts[idx] = _contacts[idx].copyWith(
        disappearingConfig: DisappearingConfig(
          enabled: true,
          durationSeconds: safeDuration,
          label: safeLabel,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } else {
      _contacts[idx] = _contacts[idx].copyWith(
        clearDisappearingConfig: true,
      );
    }
    _notify();

    if (_firebaseUid == null) return;

    _guardWrite(
      _db.collection('customers').doc(targetCustomerId).update({
        'disappearingEnabled': enabled,
        'disappearingSeconds': safeDuration,
        'disappearingLabel': safeLabel,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      'customers/$targetCustomerId',
    );
  }

  List<ChatMessage> getMessagesForChat(String chatId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_role == AppUserRole.standard && chatId == 'c_admin') {
      final uid = _firebaseUid ?? '';
      return (_customerMessagesMap[uid] ?? const <ChatMessage>[])
          .where((m) => m.expiresAt == null || m.expiresAt! > now)
          .toList();
    }
    final direct = _customerMessagesMap[chatId];
    if (direct != null) {
      return direct
          .where((m) => m.expiresAt == null || m.expiresAt! > now)
          .toList();
    }
    final grp = _groupMessagesMap[chatId];
    if (grp != null) {
      return grp
          .where((m) => m.expiresAt == null || m.expiresAt! > now)
          .toList();
    }
    return const <ChatMessage>[];
  }

  List<ChatMessage> getAllStarredMessages() {
    final result = <ChatMessage>[];
    if (_role == AppUserRole.standard) {
      final uid = _firebaseUid ?? '';
      for (final m in _customerMessagesMap[uid] ?? const <ChatMessage>[]) {
        if (m.isStarred && m.isDeletedForEveryone != true) {
          result.add(m);
        }
      }
      return result;
    }

    for (final msgs in _customerMessagesMap.values) {
      for (final m in msgs) {
        if (m.isStarred && m.isDeletedForEveryone != true) {
          result.add(m);
        }
      }
    }
    for (final msgs in _groupMessagesMap.values) {
      for (final m in msgs) {
        if (m.isStarred && m.isDeletedForEveryone != true) {
          result.add(m);
        }
      }
    }
    result.sort((a, b) => (b.createdAtMs ?? 0).compareTo(a.createdAtMs ?? 0));
    return result;
  }

  List<ChatMessage> getStarredMessagesForContact(String contactId) {
    return getMessagesForChat(contactId)
        .where((m) => m.isStarred && m.isDeletedForEveryone != true)
        .toList();
  }

  List<ChatMessage> getAllMessagesForAdminSearch() {
    if (_role != AppUserRole.admin) return const <ChatMessage>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    final result = <ChatMessage>[];
    for (final msgs in _customerMessagesMap.values) {
      for (final m in msgs) {
        if (m.isDeletedForEveryone != true &&
            (m.expiresAt == null || m.expiresAt! > now)) {
          result.add(m);
        }
      }
    }
    for (final msgs in _groupMessagesMap.values) {
      for (final m in msgs) {
        if (m.isDeletedForEveryone != true &&
            (m.expiresAt == null || m.expiresAt! > now)) {
          result.add(m);
        }
      }
    }
    result.sort((a, b) {
      final cmp = (b.createdAtMs ?? 0).compareTo(a.createdAtMs ?? 0);
      return cmp != 0 ? cmp : b.id.compareTo(a.id);
    });
    return result;
  }

  ChatMessage sendMessage(
    String chatId,
    String text, {
    SharedMedia? media,
    MessageReplyTo? replyTo,
  }) {
    final uid = _firebaseUid ?? '';
    if (uid.isEmpty) {
      throw Exception('Authentication required to send messages.');
    }
    if (!checkRateLimit('sendMessage', uid, 30, 60000)) {
      throw Exception('Slow down slightly — message rate limit reached.');
    }

    final isStandardAdminChat =
        _role == AppUserRole.standard && chatId == 'c_admin';
    final targetDocChatId =
        isStandardAdminChat ? uid : _sanitizeId(chatId, 'c');
    final isGroup =
        _role == AppUserRole.admin && _groups.any((g) => g.id == chatId);

    final contactIdx = isStandardAdminChat
        ? (_contacts.isNotEmpty ? 0 : -1)
        : _contacts.indexWhere((c) => c.id == targetDocChatId);
    final contact = contactIdx != -1 ? _contacts[contactIdx] : null;

    if (contact != null && contact.isBlocked) {
      throw Exception('Cannot send messages to a blocked contact.');
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final msgId = _sanitizeId('m_${nowMs}_${_randomToken(5)}', 'm');
    final timeStr = _formatNowTime();
    final safeText = _clampString(text, 4000, true);

    final disappearingEnabled = contact?.disappearingConfig?.enabled == true;
    final disappearingSec = contact?.disappearingConfig?.durationSeconds ?? 0;
    final expiresAt = (disappearingEnabled && disappearingSec > 0)
        ? nowMs + disappearingSec * 1000
        : 0;

    final newMsg = ChatMessage(
      id: msgId,
      chatId: chatId,
      senderId: 'me',
      senderUid: uid,
      senderName: _user.name.isNotEmpty
          ? _user.name
          : (_role == AppUserRole.admin ? 'Sir' : 'Member'),
      text: safeText,
      timestamp: timeStr,
      createdAtMs: nowMs,
      isStarred: false,
      isPinned: false,
      isDeletedForEveryone: false,
      status: MessageStatus.sent,
      media: media?.copyWith(
        id: media.id.isNotEmpty ? media.id : 'med_$msgId',
        chatId: chatId,
        senderId: 'me',
        timestamp: timeStr,
      ),
      replyTo: replyTo,
      isDisappearing: disappearingEnabled && disappearingSec > 0,
      expiresAt: expiresAt > 0 ? expiresAt : null,
    );

    // Optimistic local state
    if (isGroup) {
      final existing = _groupMessagesMap[targetDocChatId] ?? const <ChatMessage>[];
      _groupMessagesMap[targetDocChatId] = [...existing, newMsg];
    } else if (targetDocChatId.isNotEmpty) {
      final existing =
          _customerMessagesMap[targetDocChatId] ?? const <ChatMessage>[];
      _customerMessagesMap[targetDocChatId] = [...existing, newMsg];
    }

    final mediaSnippet = switch (media?.type) {
      MediaType.pdf => '📄 PDF Document',
      MediaType.video => '🎬 Video',
      MediaType.audio => '🎵 Voice Note',
      MediaType.document => '📝 Document',
      MediaType.file => '📁 File',
      _ => '📷 Shared photo',
    };
    final preview =
        _clampString(safeText.isNotEmpty ? safeText : mediaSnippet, 500);

    if (contactIdx != -1) {
      _contacts[contactIdx] = _contacts[contactIdx].copyWith(
        lastMessage: preview,
        lastMessageTime: timeStr,
        lastActivityAt: nowMs,
      );
    } else if (isGroup) {
      final grpIdx = _groups.indexWhere((g) => g.id == targetDocChatId);
      if (grpIdx != -1) {
        _groups[grpIdx] = _groups[grpIdx].copyWith(
          lastMessage: preview,
          lastMessageTime: timeStr,
        );
      }
    }
    _notify();

    // Persist to Firestore
    if (targetDocChatId.isNotEmpty) {
      final collectionRef = isGroup
          ? _db.collection('groups').doc(targetDocChatId).collection('messages')
          : _db
              .collection('customers')
              .doc(targetDocChatId)
              .collection('messages');
      final collectionPath = isGroup
          ? 'groups/$targetDocChatId/messages'
          : 'customers/$targetDocChatId/messages';

      final fsPayload = <String, dynamic>{
        'id': msgId,
        'chatId': targetDocChatId,
        'senderUid': uid,
        'senderRole': _role.value,
        'senderName': _clampString(
          _role == AppUserRole.admin
              ? (_coachProfile.displayName.isNotEmpty
                  ? _coachProfile.displayName
                  : 'Sir')
              : (_user.name.isNotEmpty ? _user.name : 'Member'),
          120,
        ),
        'text': safeText,
        'timestamp': timeStr,
        'isStarred': false,
        'isPinned': false,
        'isDeletedForEveryone': false,
        'status': 'sent',
        'expiresAt': expiresAt,
        'isDisappearing': expiresAt > 0,
        'hiddenForUids': const <String>[],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (media != null) {
        fsPayload['media'] = this._serializeMediaForFirestore(media, msgId);
      }
      if (replyTo != null && replyTo.id.isNotEmpty) {
        fsPayload['replyTo'] = {
          'id': _clampString(replyTo.id, 128),
          'senderName': _clampString(
            replyTo.senderName.isNotEmpty ? replyTo.senderName : 'Message',
            120,
          ),
          'text': _clampString(replyTo.text, 500),
        };
      }

      _guardWrite(
        collectionRef.doc(msgId).set(fsPayload),
        OperationType.create,
        '$collectionPath/$msgId',
      );

      if (isGroup) {
        _guardWrite(
          _db.collection('groups').doc(targetDocChatId).update({
            'lastMessage': preview,
            'lastMessageTime': timeStr,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
          OperationType.update,
          'groups/$targetDocChatId',
        );
      } else if (contact?.isBlocked != true) {
        _typingIdleTimers.remove(targetDocChatId)?.cancel();
        _localTypingActive[targetDocChatId] = false;
        _lastTypingWriteMs.remove(targetDocChatId);
        final threadPatch = <String, dynamic>{
          'lastMessage': preview,
          'lastMessageTime': timeStr,
          'lastActivityAt': nowMs,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (_role == AppUserRole.standard) {
          threadPatch['unreadByAdmin'] = FieldValue.increment(1);
          threadPatch['unreadByUser'] = 0;
          threadPatch['userTyping'] = false;
          threadPatch['userTypingAt'] = 0;
        } else {
          threadPatch['unreadByUser'] = FieldValue.increment(1);
          threadPatch['unreadByAdmin'] = 0;
          threadPatch['adminTyping'] = false;
          threadPatch['adminTypingAt'] = 0;
        }
        _guardWrite(
          _db.collection('customers').doc(targetDocChatId).update(threadPatch),
          OperationType.update,
          'customers/$targetDocChatId',
        );
      }
    }

    return newMsg;
  }

  ({ChatMessage msg, bool isGroup, String docChatId, int index})?
      _findMessageLocation(String messageId) {
    for (final entry in _customerMessagesMap.entries) {
      final idx = entry.value.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        return (
          msg: entry.value[idx],
          isGroup: false,
          docChatId: entry.key,
          index: idx,
        );
      }
    }
    for (final entry in _groupMessagesMap.entries) {
      final idx = entry.value.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        return (
          msg: entry.value[idx],
          isGroup: true,
          docChatId: entry.key,
          index: idx,
        );
      }
    }
    return null;
  }

  DocumentReference<Map<String, dynamic>> _messageDocRef(
    bool isGroup,
    String docChatId,
    String messageId,
  ) {
    return isGroup
        ? _db
            .collection('groups')
            .doc(docChatId)
            .collection('messages')
            .doc(messageId)
        : _db
            .collection('customers')
            .doc(docChatId)
            .collection('messages')
            .doc(messageId);
  }

  String _messagePath(bool isGroup, String docChatId, String messageId) {
    return isGroup
        ? 'groups/$docChatId/messages/$messageId'
        : 'customers/$docChatId/messages/$messageId';
  }

  bool toggleStarMessage(String messageId) {
    final loc = _findMessageLocation(messageId);
    if (loc == null) return false;
    final nextStar = !loc.msg.isStarred;
    final targetMap =
        loc.isGroup ? _groupMessagesMap : _customerMessagesMap;
    final list = List<ChatMessage>.from(targetMap[loc.docChatId] ?? const []);
    list[loc.index] = loc.msg.copyWith(isStarred: nextStar);
    targetMap[loc.docChatId] = list;
    _notify();

    _guardWrite(
      _messageDocRef(loc.isGroup, loc.docChatId, messageId).update({
        'isStarred': nextStar,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      _messagePath(loc.isGroup, loc.docChatId, messageId),
    );

    return nextStar;
  }

  bool togglePinMessage(String messageId) {
    final loc = _findMessageLocation(messageId);
    if (loc == null) return false;
    final nextPin = !(loc.msg.isPinned == true);
    final targetMap =
        loc.isGroup ? _groupMessagesMap : _customerMessagesMap;
    final list = List<ChatMessage>.from(targetMap[loc.docChatId] ?? const []);
    list[loc.index] = loc.msg.copyWith(isPinned: nextPin);
    targetMap[loc.docChatId] = list;
    _notify();

    _guardWrite(
      _messageDocRef(loc.isGroup, loc.docChatId, messageId).update({
        'isPinned': nextPin,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      _messagePath(loc.isGroup, loc.docChatId, messageId),
    );

    return nextPin;
  }

  void deleteMessageForMe(String messageId) {
    final loc = _findMessageLocation(messageId);
    final uid = _firebaseUid;
    if (loc == null || uid == null) return;

    final targetMap =
        loc.isGroup ? _groupMessagesMap : _customerMessagesMap;
    targetMap[loc.docChatId] = (targetMap[loc.docChatId] ?? const <ChatMessage>[])
        .where((m) => m.id != messageId)
        .toList();
    _notify();

    _guardWrite(
      _messageDocRef(loc.isGroup, loc.docChatId, messageId).update({
        'hiddenForUids': FieldValue.arrayUnion([uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      _messagePath(loc.isGroup, loc.docChatId, messageId),
    );
  }

  void deleteMessageForEveryone(String messageId) {
    final loc = _findMessageLocation(messageId);
    final uid = _firebaseUid;
    if (loc == null || uid == null) return;

    // Authorization check aligned with Firestore rules: only admin or original sender
    if (_role != AppUserRole.admin && loc.msg.senderUid != uid) {
      throw Exception('You can only delete your own messages for everyone.');
    }

    final targetMap =
        loc.isGroup ? _groupMessagesMap : _customerMessagesMap;
    final list = List<ChatMessage>.from(targetMap[loc.docChatId] ?? const []);
    list[loc.index] = loc.msg.copyWith(
      text: '🚫 This message was deleted',
      clearMedia: true,
      isDeletedForEveryone: true,
    );
    targetMap[loc.docChatId] = list;
    _notify();

    _guardWrite(
      _messageDocRef(loc.isGroup, loc.docChatId, messageId).update({
        'isDeletedForEveryone': true,
        'text': '🚫 This message was deleted',
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      _messagePath(loc.isGroup, loc.docChatId, messageId),
    );
  }

  ClearChatResult clearChat(String chatId, bool keepStarred) {
    final uid = _firebaseUid;
    if (uid == null) {
      return const ClearChatResult(deletedCount: 0, remainingCount: 0);
    }

    final isStandardAdminChat =
        _role == AppUserRole.standard && chatId == 'c_admin';
    final docChatId = isStandardAdminChat ? uid : chatId;
    final isGroup =
        _role == AppUserRole.admin && _groups.any((g) => g.id == chatId);

    final currentList = isGroup
        ? (_groupMessagesMap[docChatId] ?? const <ChatMessage>[])
        : (_customerMessagesMap[docChatId] ?? const <ChatMessage>[]);

    final toDelete =
        currentList.where((m) => !(keepStarred && m.isStarred)).toList();
    final remaining =
        currentList.where((m) => keepStarred && m.isStarred).toList();

    if (isGroup) {
      _groupMessagesMap[docChatId] = remaining;
    } else {
      _customerMessagesMap[docChatId] = remaining;
    }

    String preview = 'Chat cleared';
    String previewTime = _formatNowTime();
    if (remaining.isNotEmpty) {
      final last = remaining.last;
      preview = last.text.isNotEmpty
          ? last.text
          : (last.media?.name.isNotEmpty == true
              ? last.media!.name
              : 'Shared Media');
      previewTime = last.timestamp;
    }

    final contactIdx = isStandardAdminChat
        ? (_contacts.isNotEmpty ? 0 : -1)
        : _contacts.indexWhere((c) => c.id == docChatId);
    final contact = contactIdx != -1 ? _contacts[contactIdx] : null;

    if (contactIdx != -1) {
      _contacts[contactIdx] = _contacts[contactIdx].copyWith(
        lastMessage: preview,
        lastMessageTime: previewTime,
      );
    } else if (isGroup) {
      final grpIdx = _groups.indexWhere((g) => g.id == docChatId);
      if (grpIdx != -1) {
        _groups[grpIdx] = _groups[grpIdx].copyWith(
          lastMessage: preview,
          lastMessageTime: previewTime,
        );
      }
    }
    _notify();

    final collectionRef = isGroup
        ? _db.collection('groups').doc(docChatId).collection('messages')
        : _db.collection('customers').doc(docChatId).collection('messages');
    final collectionPath = isGroup
        ? 'groups/$docChatId/messages'
        : 'customers/$docChatId/messages';

    if (toDelete.isNotEmpty) {
      final batch = _db.batch();
      for (final m in toDelete) {
        final msgRef = collectionRef.doc(m.id);
        if (_role == AppUserRole.admin) {
          batch.delete(msgRef);
        } else {
          batch.update(msgRef, {
            'hiddenForUids': FieldValue.arrayUnion([uid]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (isGroup) {
        batch.update(_db.collection('groups').doc(docChatId), {
          'lastMessage': _clampString(preview, 500),
          'lastMessageTime': _clampString(previewTime, 40),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else if (contact?.isBlocked != true) {
        final threadPatch = <String, dynamic>{
          'lastMessage': _clampString(preview, 500),
          'lastMessageTime': _clampString(previewTime, 40),
          'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
          'unreadByUser': 0,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (_role == AppUserRole.admin) {
          threadPatch['unreadByAdmin'] = 0;
        }
        batch.update(_db.collection('customers').doc(docChatId), threadPatch);
      }

      _guardWrite(batch.commit(), OperationType.write, collectionPath);
    }

    return ClearChatResult(
      deletedCount: toDelete.length,
      remainingCount: remaining.length,
    );
  }

  void addReaction(String messageId, String emoji) {
    if (!kAllowedReactionEmojis.contains(emoji)) return;
    if (!checkRateLimit('react', _firebaseUid, 40, 60000)) return;
    final loc = _findMessageLocation(messageId);
    if (loc == null) return;

    final nextReactions = <String, int>{...(loc.msg.reactions ?? const {})};
    nextReactions[emoji] = min(999, (nextReactions[emoji] ?? 0) + 1);

    final targetMap =
        loc.isGroup ? _groupMessagesMap : _customerMessagesMap;
    final list = List<ChatMessage>.from(targetMap[loc.docChatId] ?? const []);
    list[loc.index] = loc.msg.copyWith(reactions: nextReactions);
    targetMap[loc.docChatId] = list;
    _notify();

    _guardWrite(
      _messageDocRef(loc.isGroup, loc.docChatId, messageId).update({
        'reactions': nextReactions,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      _messagePath(loc.isGroup, loc.docChatId, messageId),
    );
  }
}

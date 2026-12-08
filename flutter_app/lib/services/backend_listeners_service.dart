part of 'backend_service.dart';

extension BackendListenersExtension on SmartFitBackendService {
  // =========================================================================
  // REAL-TIME FIRESTORE LISTENERS
  // =========================================================================

  void _attachAdminListeners(String uid) {
    // 1. Admin's own /users/{uid}
    final unsubUser = _db.collection('users').doc(uid).snapshots().listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          this._applyUserDocData(d);
          _notify();
        }
      },
      onError: (Object err) =>
          firebaseService.handleFirestoreError(err, OperationType.get, 'users/$uid'),
    );
    _coreSubscriptions.add(unsubUser);

    // 2. /coachProfile/primary
    final unsubCoach =
        _db.collection('coachProfile').doc('primary').snapshots().listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          _coachProfile = CoachProfileDoc(
            uid: d['uid'] is String ? d['uid'] as String : uid,
            displayName: d['displayName'] is String
                ? d['displayName'] as String
                : 'Sir',
            actualName: d['actualName'] is String
                ? d['actualName'] as String
                : _user.name,
            phone: d['phone'] is String ? d['phone'] as String : '',
            photoURL:
                d['photoURL'] is String ? d['photoURL'] as String : '',
            isOnline: d['isOnline'] == true,
            lastActiveAt: d['lastActiveAt'] is num
                ? (d['lastActiveAt'] as num).toInt()
                : DateTime.now().millisecondsSinceEpoch,
          );
          _notify();
        }
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.get,
        'coachProfile/primary',
      ),
    );
    _coreSubscriptions.add(unsubCoach);

    // 3. All customer threads (/customers)
    final unsubCustomers = _db.collection('customers').snapshots().listen(
      (snapshot) {
        final nextContacts = <Contact>[];
        final activeIds = <String>{};

        for (final docSnap in snapshot.docs) {
          final contact =
              _mapCustomerDocToContact(docSnap.data(), AppUserRole.admin);
          nextContacts.add(contact);
          activeIds.add(contact.id);
          _ensureCustomerMessageListener(contact.id);
        }

        final removedIds = _customerMsgSubs.keys
            .where((cid) => !activeIds.contains(cid))
            .toList();
        for (final cid in removedIds) {
          _customerMsgSubs.remove(cid)?.cancel();
          _customerMessagesMap.remove(cid);
        }

        nextContacts.sort(
          (a, b) => (b.lastActivityAt ?? 0).compareTo(a.lastActivityAt ?? 0),
        );
        _contacts = nextContacts;
        this._syncTypingExpiryWatcher();
        _notify();
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.list,
        'customers',
      ),
    );
    _coreSubscriptions.add(unsubCustomers);

    // 4. All groups (/groups)
    final unsubGroups = _db.collection('groups').snapshots().listen(
      (snapshot) {
        final nextGroups = <ChatGroup>[];
        final activeGroupIds = <String>{};

        for (final docSnap in snapshot.docs) {
          final d = docSnap.data();
          final gid = (d['id'] ?? docSnap.id).toString();
          activeGroupIds.add(gid);
          _ensureGroupListeners(gid);

          final cachedMembers = _groupMembersCache[gid] ?? const <String>[];
          final createdTs = d['createdAt'];
          final createdDateStr = createdTs is Timestamp
              ? createdTs.toDate().toIso8601String().split('T').first
              : getTodayDateKey();

          nextGroups.add(
            ChatGroup(
              id: gid,
              name: (d['name'] ?? '').toString(),
              description: (d['description'] ?? '').toString(),
              avatar: (d['avatar'] ?? '').toString(),
              memberIds: cachedMembers,
              createdBy: (d['createdByUid'] ?? '').toString(),
              createdAt: createdDateStr,
              unreadCount:
                  d['unreadCount'] is num ? (d['unreadCount'] as num).toInt() : 0,
              lastMessage:
                  d['lastMessage'] is String ? d['lastMessage'] as String : '',
              lastMessageTime: d['lastMessageTime'] is String
                  ? d['lastMessageTime'] as String
                  : '',
            ),
          );
        }

        final removedGroupMsgs = _groupMsgSubs.keys
            .where((gid) => !activeGroupIds.contains(gid))
            .toList();
        for (final gid in removedGroupMsgs) {
          _groupMsgSubs.remove(gid)?.cancel();
          _groupMessagesMap.remove(gid);
        }

        final removedGroupMembers = _groupMemberSubs.keys
            .where((gid) => !activeGroupIds.contains(gid))
            .toList();
        for (final gid in removedGroupMembers) {
          _groupMemberSubs.remove(gid)?.cancel();
          _groupMembersCache.remove(gid);
        }

        _groups = nextGroups;
        _notify();
      },
      onError: (Object err) =>
          firebaseService.handleFirestoreError(err, OperationType.list, 'groups'),
    );
    _coreSubscriptions.add(unsubGroups);

    // 5. All reports (/reports)
    final unsubReports = _db.collection('reports').snapshots().listen(
      (snapshot) {
        final nextReports =
            snapshot.docs.map((docSnap) => _mapReportDoc(docSnap.data())).toList();
        nextReports.sort(
          (a, b) =>
              (b.submittedTimestamp ?? 0).compareTo(a.submittedTimestamp ?? 0),
        );
        _assignedReports = nextReports;
        _notify();
      },
      onError: (Object err) =>
          firebaseService.handleFirestoreError(err, OperationType.list, 'reports'),
    );
    _coreSubscriptions.add(unsubReports);

    // 6. Admin reminders (/adminReminders)
    final unsubReminders = _db.collection('adminReminders').snapshots().listen(
      (snapshot) {
        final nextReminders = <WellnessReminder>[];
        for (final docSnap in snapshot.docs) {
          final d = docSnap.data();
          final rawDays = d['repeatDays'];
          nextReminders.add(
            WellnessReminder(
              id: (d['id'] ?? docSnap.id).toString(),
              title: (d['title'] ?? '').toString(),
              category: ReminderCategory.fromString(d['category']?.toString()),
              time: (d['time'] ?? '07:30').toString(),
              period: ReminderPeriod.fromString(d['period']?.toString()),
              repeatDays: rawDays is List
                  ? rawDays.map((e) => e.toString()).toList()
                  : const <String>[],
              isEnabled: d['isEnabled'] == true,
              notes: d['notes'] is String ? d['notes'] as String : '',
            ),
          );
        }
        _reminders = nextReminders;
        _notify();
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.list,
        'adminReminders',
      ),
    );
    _coreSubscriptions.add(unsubReminders);
  }

  void _attachStandardUserListeners(String uid) {
    // 1. Standard user's /users/{uid}
    final unsubUser = _db.collection('users').doc(uid).snapshots().listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          this._applyUserDocData(d);
          _notify();
        }
      },
      onError: (Object err) =>
          firebaseService.handleFirestoreError(err, OperationType.get, 'users/$uid'),
    );
    _coreSubscriptions.add(unsubUser);

    // 2. /coachProfile/primary (Sir's live status & phone)
    final unsubCoach =
        _db.collection('coachProfile').doc('primary').snapshots().listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          _coachProfile = CoachProfileDoc(
            uid: d['uid'] is String ? d['uid'] as String : '',
            displayName: d['displayName'] is String
                ? d['displayName'] as String
                : 'Sir',
            actualName: d['actualName'] is String
                ? d['actualName'] as String
                : 'SmartFit Coach',
            phone: d['phone'] is String ? d['phone'] as String : '',
            photoURL:
                d['photoURL'] is String ? d['photoURL'] as String : '',
            isOnline: d['isOnline'] == true,
            lastActiveAt:
                d['lastActiveAt'] is num ? (d['lastActiveAt'] as num).toInt() : 0,
          );
          _notify();
        }
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.get,
        'coachProfile/primary',
      ),
    );
    _coreSubscriptions.add(unsubCoach);

    // 3. Standard user's own thread /customers/{uid}
    final unsubMyThread =
        _db.collection('customers').doc(uid).snapshots().listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          final contact = _mapCustomerDocToContact(d, AppUserRole.standard);
          _contacts = [contact];
          this._syncTypingExpiryWatcher();
          _notify();
        }
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.get,
        'customers/$uid',
      ),
    );
    _coreSubscriptions.add(unsubMyThread);

    // 4. Standard user's own messages (/customers/{uid}/messages where chatId == uid)
    final unsubMessages = _db
        .collection('customers')
        .doc(uid)
        .collection('messages')
        .where('chatId', isEqualTo: uid)
        .snapshots()
        .listen(
      (snapshot) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final prevById = {
          for (final m in (_customerMessagesMap[uid] ?? const <ChatMessage>[]))
            m.id: m,
        };
        final msgs = <ChatMessage>[];
        for (final docSnap in snapshot.docs) {
          final d = docSnap.data();
          final rawHidden = d['hiddenForUids'];
          final hiddenFor = rawHidden is List
              ? rawHidden.map((e) => e.toString()).toList()
              : const <String>[];
          if (hiddenFor.contains(uid)) continue;
          final docId = (d['id'] ?? docSnap.id).toString();
          final mapped = _mapMessageDoc(
            d,
            AppUserRole.standard,
            cachedCreatedAtMs: prevById[docId]?.createdAtMs,
          );
          if (mapped.expiresAt == null || mapped.expiresAt! > now) {
            msgs.add(mapped);
          }
        }
        msgs.sort((a, b) {
          final cmp = (a.createdAtMs ?? 0).compareTo(b.createdAtMs ?? 0);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
        _customerMessagesMap[uid] = msgs;
        _notify();
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.list,
        'customers/$uid/messages',
      ),
    );
    _coreSubscriptions.add(unsubMessages);

    // 5. Standard user's reports (/reports where customerUid == uid)
    final unsubReports = _db
        .collection('reports')
        .where('customerUid', isEqualTo: uid)
        .snapshots()
        .listen(
      (snapshot) {
        final nextReports =
            snapshot.docs.map((docSnap) => _mapReportDoc(docSnap.data())).toList();
        nextReports.sort(
          (a, b) =>
              (b.submittedTimestamp ?? 0).compareTo(a.submittedTimestamp ?? 0),
        );
        _assignedReports = nextReports;
        _notify();
      },
      onError: (Object err) =>
          firebaseService.handleFirestoreError(err, OperationType.list, 'reports'),
    );
    _coreSubscriptions.add(unsubReports);

    // 6. Standard user's today screen time (/users/{uid}/screenTime/{today})
    final todayKey = getTodayDateKey();
    final unsubScreenTime = _db
        .collection('users')
        .doc(uid)
        .collection('screenTime')
        .doc(todayKey)
        .snapshots()
        .listen(
      (snap) {
        final d = snap.data();
        if (snap.exists && d != null) {
          _screenTimeDocExists = true;
          _screenTime = UserScreenTimeState(
            dateKey: (d['dateKey'] ?? todayKey).toString(),
            totalSecondsToday: d['totalSecondsToday'] is num
                ? (d['totalSecondsToday'] as num).toInt()
                : 0,
            dailyLimitMinutes: d['dailyLimitMinutes'] is num
                ? (d['dailyLimitMinutes'] as num).toInt()
                : 45,
            dailyScreenGoalMinutes: d['dailyScreenGoalMinutes'] is num
                ? (d['dailyScreenGoalMinutes'] as num).toInt()
                : 240,
            focusReminderEnabled: d['focusReminderEnabled'] is bool
                ? d['focusReminderEnabled'] as bool
                : true,
            breakdownSeconds: ScreenTimeBreakdown(
              dashboard: d['dashboardSeconds'] is num
                  ? (d['dashboardSeconds'] as num).toInt()
                  : 0,
              reports: d['reportsSeconds'] is num
                  ? (d['reportsSeconds'] as num).toInt()
                  : 0,
              chat:
                  d['chatSeconds'] is num ? (d['chatSeconds'] as num).toInt() : 0,
            ),
          );
          _notify();
        } else {
          _screenTimeDocExists = false;
          _screenTime = createEmptyScreenTime();
        }
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.get,
        'users/$uid/screenTime/$todayKey',
      ),
    );
    _coreSubscriptions.add(unsubScreenTime);
  }

  void _ensureCustomerMessageListener(String customerId) {
    if (_customerMsgSubs.containsKey(customerId)) return;
    final sub = _db
        .collection('customers')
        .doc(customerId)
        .collection('messages')
        .snapshots()
        .listen(
      (snapshot) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final prevById = {
          for (final m
              in (_customerMessagesMap[customerId] ?? const <ChatMessage>[]))
            m.id: m,
        };
        final msgs = <ChatMessage>[];
        for (final docSnap in snapshot.docs) {
          final d = docSnap.data();
          final rawHidden = d['hiddenForUids'];
          final hiddenFor = rawHidden is List
              ? rawHidden.map((e) => e.toString()).toList()
              : const <String>[];
          if (_firebaseUid != null && hiddenFor.contains(_firebaseUid)) {
            continue;
          }
          final docId = (d['id'] ?? docSnap.id).toString();
          final mapped = _mapMessageDoc(
            d,
            AppUserRole.admin,
            cachedCreatedAtMs: prevById[docId]?.createdAtMs,
          );
          if (mapped.expiresAt == null || mapped.expiresAt! > now) {
            msgs.add(mapped);
          }
        }
        msgs.sort((a, b) {
          final cmp = (a.createdAtMs ?? 0).compareTo(b.createdAtMs ?? 0);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });
        _customerMessagesMap[customerId] = msgs;
        _notify();
      },
      onError: (Object err) => firebaseService.handleFirestoreError(
        err,
        OperationType.list,
        'customers/$customerId/messages',
      ),
    );
    _customerMsgSubs[customerId] = sub;
  }

  void _ensureGroupListeners(String groupId) {
    if (!_groupMsgSubs.containsKey(groupId)) {
      final subMsg = _db
          .collection('groups')
          .doc(groupId)
          .collection('messages')
          .snapshots()
          .listen(
        (snapshot) {
          final now = DateTime.now().millisecondsSinceEpoch;
          final prevById = {
            for (final m
                in (_groupMessagesMap[groupId] ?? const <ChatMessage>[]))
              m.id: m,
          };
          final msgs = <ChatMessage>[];
          for (final docSnap in snapshot.docs) {
            final d = docSnap.data();
            final docId = (d['id'] ?? docSnap.id).toString();
            final mapped = _mapMessageDoc(
              d,
              AppUserRole.admin,
              cachedCreatedAtMs: prevById[docId]?.createdAtMs,
            );
            if (mapped.expiresAt == null || mapped.expiresAt! > now) {
              msgs.add(mapped);
            }
          }
          msgs.sort((a, b) {
            final cmp = (a.createdAtMs ?? 0).compareTo(b.createdAtMs ?? 0);
            return cmp != 0 ? cmp : a.id.compareTo(b.id);
          });
          _groupMessagesMap[groupId] = msgs;
          _notify();
        },
        onError: (Object err) => firebaseService.handleFirestoreError(
          err,
          OperationType.list,
          'groups/$groupId/messages',
        ),
      );
      _groupMsgSubs[groupId] = subMsg;
    }

    if (!_groupMemberSubs.containsKey(groupId)) {
      final subMem = _db
          .collection('groups')
          .doc(groupId)
          .collection('members')
          .snapshots()
          .listen(
        (snapshot) {
          final memberIds = <String>[];
          for (final docSnap in snapshot.docs) {
            final d = docSnap.data();
            memberIds.add((d['contactId'] ?? docSnap.id).toString());
          }
          _groupMembersCache[groupId] = memberIds;
          final groupIdx = _groups.indexWhere((g) => g.id == groupId);
          if (groupIdx != -1) {
            _groups[groupIdx] = _groups[groupIdx].copyWith(memberIds: memberIds);
            _notify();
          }
        },
        onError: (Object err) => firebaseService.handleFirestoreError(
          err,
          OperationType.list,
          'groups/$groupId/members',
        ),
      );
      _groupMemberSubs[groupId] = subMem;
    }
  }

  // =========================================================================
  // DOCUMENT MAPPERS (Firestore <-> UI Types)
  // =========================================================================

  Contact _mapCustomerDocToContact(
    Map<String, dynamic> d,
    AppUserRole viewerRole,
  ) {
    final id = (d['id'] ?? d['uid'] ?? '').toString();
    final disappearingEnabled = d['disappearingEnabled'] == true;
    final disappearingSeconds = d['disappearingSeconds'] is num
        ? (d['disappearingSeconds'] as num).toInt()
        : 0;
    final disappearingLabel = d['disappearingLabel'] is String
        ? sanitizeText(d['disappearingLabel'], 40)
        : 'Off';

    return Contact(
      id: id,
      uid: d['uid'] is String ? d['uid'] as String : id,
      savedName: sanitizeText(
        d['savedName'] ?? d['actualName'] ?? 'SmartFit Member',
        120,
      ),
      actualName: sanitizeText(
        d['actualName'] ?? d['savedName'] ?? 'SmartFit Member',
        120,
      ),
      phone: d['phone'] is String ? sanitizePhone(d['phone']) : '',
      email: d['email'] is String ? sanitizeText(d['email'], 160) : '',
      avatar: d['avatar'] is String
          ? sanitizeMediaUrl(d['avatar'], MediaUrlContext.avatar)
          : '',
      bio: d['bio'] is String ? sanitizeText(d['bio'], 400, true) : '',
      isCustomer: d['isCustomer'] == true,
      isBlocked: d['isBlocked'] == true,
      isPinned: d['isPinned'] == true,
      pinnedAt: d['pinnedAt'] is num ? (d['pinnedAt'] as num).toInt() : 0,
      isOnline: d['isOnline'] == true,
      lastSeen: d['lastSeen'] is String
          ? sanitizeText(d['lastSeen'], 60)
          : 'Offline',
      lastMessage: d['lastMessage'] is String
          ? sanitizeText(d['lastMessage'], 500)
          : '',
      lastMessageTime: d['lastMessageTime'] is String
          ? sanitizeText(d['lastMessageTime'], 40)
          : '',
      lastActivityAt: d['lastActivityAt'] is num
          ? (d['lastActivityAt'] as num).toInt()
          : 0,
      unreadCount: viewerRole == AppUserRole.admin
          ? (d['unreadByAdmin'] is num
              ? (d['unreadByAdmin'] as num).toInt()
              : 0)
          : (d['unreadByUser'] is num
              ? (d['unreadByUser'] as num).toInt()
              : 0),
      disappearingConfig: disappearingEnabled
          ? DisappearingConfig(
              enabled: true,
              durationSeconds: disappearingSeconds,
              label: disappearingLabel,
            )
          : null,
      isUserTyping: d['userTyping'] == true,
      userTypingAt:
          d['userTypingAt'] is num ? (d['userTypingAt'] as num).toInt() : 0,
      isAdminTyping: d['adminTyping'] == true,
      adminTypingAt:
          d['adminTypingAt'] is num ? (d['adminTypingAt'] as num).toInt() : 0,
    );
  }

  MediaUrlContext _mediaTypeToUrlContext(MediaType type) {
    switch (type) {
      case MediaType.video:
        return MediaUrlContext.video;
      case MediaType.audio:
        return MediaUrlContext.audio;
      case MediaType.pdf:
        return MediaUrlContext.pdf;
      case MediaType.image:
        return MediaUrlContext.image;
      case MediaType.document:
      case MediaType.file:
        return MediaUrlContext.file;
    }
  }

  SharedMedia _mapMediaFromFirestore(
    Map<String, dynamic> rawMedia,
    String id,
    String chatId,
    String senderId,
    String timestamp,
  ) {
    final rawType = (rawMedia['type'] ?? 'image').toString();
    final mimeType = rawMedia['mimeType'] is String
        ? sanitizeText(rawMedia['mimeType'], 100)
        : null;

    MediaType uiType = MediaType.image;
    if (rawType == 'video') {
      uiType = MediaType.video;
    } else if (rawType == 'voice' || rawType == 'audio') {
      uiType = MediaType.audio;
    } else if (rawType == 'pdf') {
      if (mimeType == 'application/x-smartfit-document') {
        uiType = MediaType.document;
      } else if (mimeType == 'application/octet-stream') {
        uiType = MediaType.file;
      } else {
        uiType = MediaType.pdf;
      }
    }

    final urlCtx = _mediaTypeToUrlContext(uiType);
    final storedUrl = rawMedia['url'] is String
        ? sanitizeMediaUrl(rawMedia['url'], urlCtx)
        : '';
    final cachedUrl =
        sanitizeMediaUrl(_localMediaUrlCache[id] ?? '', urlCtx);
    final resolvedUrl = storedUrl.isNotEmpty ? storedUrl : cachedUrl;

    final fileName = rawMedia['fileName'];
    return SharedMedia(
      id: 'med_$id',
      chatId: chatId,
      senderId: senderId,
      type: uiType,
      url: resolvedUrl,
      name: (fileName is String && fileName.isNotEmpty)
          ? sanitizeText(fileName, 200)
          : 'Attachment',
      size: rawMedia['fileSize'] is String
          ? sanitizeText(rawMedia['fileSize'], 40)
          : '',
      timestamp: timestamp,
      durationSec: rawMedia['duration'] is num
          ? (rawMedia['duration'] as num).toInt()
          : null,
      mimeType: mimeType,
    );
  }

  Map<String, dynamic> _serializeMediaForFirestore(
    SharedMedia media,
    String msgId,
  ) {
    String fsType = 'image';
    String? mimeType = media.mimeType;

    if (media.type == MediaType.video) {
      fsType = 'video';
    } else if (media.type == MediaType.audio) {
      fsType = 'audio';
    } else if (media.type == MediaType.pdf) {
      fsType = 'pdf';
    } else if (media.type == MediaType.document) {
      fsType = 'pdf';
      mimeType ??= 'application/x-smartfit-document';
    } else if (media.type == MediaType.file) {
      fsType = 'pdf';
      mimeType ??= 'application/octet-stream';
    }

    final urlCtx = _mediaTypeToUrlContext(media.type);
    var safeUrl = sanitizeMediaUrl(media.url, urlCtx);
    if (safeUrl.startsWith('blob:') || safeUrl.length > 420000) {
      _localMediaUrlCache[msgId] = safeUrl;
      safeUrl = '';
    }

    final payload = <String, dynamic>{
      'type': fsType,
      'url': safeUrl,
    };
    if (media.name.isNotEmpty) {
      payload['fileName'] = _clampString(media.name, 200);
    }
    if (media.size.isNotEmpty) {
      payload['fileSize'] = _clampString(media.size, 40);
    }
    if (media.durationSec != null) {
      payload['duration'] = media.durationSec!.clamp(0, 3600);
    }
    if (mimeType != null && mimeType.isNotEmpty) {
      payload['mimeType'] = _clampString(mimeType, 100);
    }
    return payload;
  }

  ChatMessage _mapMessageDoc(
    Map<String, dynamic> d,
    AppUserRole viewerRole, {
    int? cachedCreatedAtMs,
  }) {
    final id = (d['id'] ?? '').toString();
    final chatId = (d['chatId'] ?? '').toString();
    final senderRole = (d['senderRole'] ?? 'standard').toString();
    final senderUid = (d['senderUid'] ?? '').toString();
    final isDeleted = d['isDeletedForEveryone'] == true;

    String senderId = senderUid;
    if (senderRole == 'system') {
      senderId = 'system';
    } else if (viewerRole == AppUserRole.admin) {
      senderId = senderRole == 'admin' ? 'me' : chatId;
    } else {
      senderId = senderRole == 'standard' ? 'me' : 'c_admin';
    }

    final uiChatId =
        viewerRole == AppUserRole.standard ? 'c_admin' : chatId;
    final timestamp = (d['timestamp'] ?? '').toString();

    SharedMedia? rawMedia;
    if (!isDeleted && d['media'] is Map) {
      rawMedia = _mapMediaFromFirestore(
        Map<String, dynamic>.from(d['media'] as Map),
        id,
        uiChatId,
        senderId,
        timestamp,
      );
    }

    MessageReplyTo? replyTo;
    if (d['replyTo'] is Map) {
      final rawReply = Map<String, dynamic>.from(d['replyTo'] as Map);
      final replyId = rawReply['id']?.toString() ?? '';
      if (replyId.isNotEmpty) {
        replyTo = MessageReplyTo(
          id: replyId,
          text: rawReply['text']?.toString() ?? '',
          senderName: rawReply['senderName']?.toString() ?? '',
        );
      }
    }

    Map<String, int>? reactions;
    if (d['reactions'] is Map) {
      reactions = {};
      (d['reactions'] as Map).forEach((k, v) {
        if (v is num) {
          reactions![k.toString()] = v.toInt();
        }
      });
    }

    final rawExpires = d['expiresAt'];
    final expiresAt =
        (rawExpires is num && rawExpires > 0) ? rawExpires.toInt() : null;

    return ChatMessage(
      id: id,
      chatId: uiChatId,
      senderId: senderId,
      senderUid: senderUid,
      senderName: d['senderName'] is String ? d['senderName'] as String : null,
      text: d['text'] is String ? d['text'] as String : '',
      timestamp: timestamp,
      createdAtMs: _resolveMessageCreatedAtMs(d, id, cachedCreatedAtMs),
      isStarred: d['isStarred'] == true,
      isPinned: d['isPinned'] == true,
      isDeletedForEveryone: isDeleted,
      status: MessageStatus.fromString(d['status']?.toString()),
      expiresAt: expiresAt,
      isDisappearing: d['isDisappearing'] == true,
      media: rawMedia,
      replyTo: replyTo,
      reactions: reactions,
    );
  }

  AssignedReport _mapReportDoc(Map<String, dynamic> d) {
    final id = (d['id'] ?? '').toString();
    final customerUid = (d['customerUid'] ?? '').toString();
    final submittedTimestamp = d['submittedTimestamp'] is num
        ? (d['submittedTimestamp'] as num).toInt()
        : 0;

    SharedMedia? submittedMedia;
    if (d['submittedMedia'] is Map) {
      submittedMedia = _mapMediaFromFirestore(
        Map<String, dynamic>.from(d['submittedMedia'] as Map),
        'rep_$id',
        customerUid,
        customerUid,
        (d['submittedAt'] ?? '').toString(),
      );
    }

    String? nonEmptyStr(dynamic val) =>
        (val is String && val.isNotEmpty) ? val : null;

    return AssignedReport(
      id: id,
      customerUid: customerUid,
      title: (d['title'] ?? '').toString(),
      category: ReportCategory.fromString(d['category']?.toString()),
      description: (d['description'] ?? '').toString(),
      assignedBy: (d['assignedBy'] ?? 'Sir').toString(),
      assignedCoachId: 'c_admin',
      deadlineTime: (d['deadlineTime'] ?? '').toString(),
      deadlineDate: (d['deadlineDate'] ?? '').toString(),
      repeatInterval: d['repeatInterval'] is String
          ? d['repeatInterval'] as String
          : '',
      isRepeatingReminder: d['isRepeatingReminder'] == true,
      status: ReportStatus.fromString(d['status']?.toString()),
      submittedAt: nonEmptyStr(d['submittedAt']),
      submittedTimestamp: submittedTimestamp > 0 ? submittedTimestamp : null,
      valueSubmitted: nonEmptyStr(d['valueSubmitted']),
      attachmentName: nonEmptyStr(d['attachmentName']),
      submittedByContactId: customerUid,
      submittedByName: nonEmptyStr(d['submittedByName']),
      submittedByEmail: nonEmptyStr(d['submittedByEmail']),
      coachNote: nonEmptyStr(d['coachNote']),
      submittedMedia: submittedMedia,
    );
  }
}

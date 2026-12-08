part of 'backend_service.dart';

extension BackendSessionExtension on SmartFitBackendService {
  // =========================================================================
  // AUTH SESSION LIFECYCLE
  // =========================================================================

  Future<AppUserRole> startSession(User firebaseUser) async {
    _teardownListeners();

    final uid = _sanitizeId(firebaseUser.uid, 'u');
    _firebaseUid = uid;
    final email = sanitizeText((firebaseUser.email ?? '').trim(), 160);
    final rawDisplay = sanitizeText((firebaseUser.displayName ?? '').trim(), 120);
    final emailPrefix =
        email.contains('@') ? sanitizeText(email.split('@').first, 120) : '';
    final displayName = rawDisplay.isNotEmpty
        ? rawDisplay
        : (emailPrefix.isNotEmpty ? emailPrefix : 'Member');
    final photoURL = _clampString(
      sanitizeMediaUrl(firebaseUser.photoURL ?? '', MediaUrlContext.avatar),
      280000,
    );

    // Hydrate AES-GCM encrypted UID-scoped storage & scrub legacy plaintext keys
    await secureStorage.hydrateSecureStorageForUser(uid, [
      StorageKeys.wallpaper,
      StorageKeys.userWallpaper,
      StorageKeys.lastActiveChat,
    ]);
    await secureStorage.scrubLegacyPlaintextStorage([
      'smartfit_last_active_chat',
      StorageKeys.wallpaper,
      StorageKeys.userWallpaper,
    ]);
    _wallpaper = SmartFitBackendService._loadWallpaperSync(
      StorageKeys.wallpaper,
      uid,
    );
    _userWallpaper = SmartFitBackendService._loadWallpaperSync(
      StorageKeys.userWallpaper,
      uid,
    );

    // Check admin status: whitelist email OR existing /admins/{uid} record
    bool isAdmin = isUserAdminRole(email) && firebaseUser.emailVerified;
    if (!isAdmin) {
      try {
        final adminSnap = await _db
            .collection('admins')
            .where('uid', isEqualTo: uid)
            .get();
        if (adminSnap.docs.isNotEmpty) {
          isAdmin = true;
        }
      } catch (_) {
        // Non-admins cleanly resolve as standard
      }
    }

    _role = isAdmin ? AppUserRole.admin : AppUserRole.standard;

    _user = UserProfile(
      id: uid,
      name: displayName,
      email: email,
      role: _role,
      phone: '',
      avatar: photoURL,
      bio: '',
      wellnessGoal: '',
      country: 'United States',
      countryCode: 'US',
      countryFlag: '🇺🇸',
      language: 'English',
      languageCode: 'en',
    );

    try {
      await _ensureUserDocument(
        uid,
        displayName,
        email,
        photoURL,
      );

      if (isAdmin) {
        await _ensureAdminDocuments(uid, displayName, email, photoURL);
        this._attachAdminListeners(uid);
      } else {
        await _ensureCustomerDocument(uid, displayName, email, photoURL);
        this._attachStandardUserListeners(uid);
      }
    } catch (err) {
      firebaseService.handleFirestoreError(
        err,
        OperationType.write,
        'session/$uid',
      );
    }

    _notify();
    return _role;
  }

  Future<void> stopSession() async {
    this.clearAllTypingStates();
    if (_firebaseUid != null && _role == AppUserRole.admin) {
      await this.setAdminOffline();
    } else if (_firebaseUid != null && _role == AppUserRole.standard) {
      await this.setCustomerOffline();
    }

    if (_dirtyScreenTime) {
      await this._flushScreenTimeToFirestore();
    }

    _teardownListeners();
    _firebaseUid = null;
    _userDocReady = false;
    _customerDocReady = false;
    _screenTimeDocExists = false;
    _contacts = [];
    _groups = [];
    _customerMessagesMap.clear();
    _groupMessagesMap.clear();
    _groupMembersCache.clear();
    _reminders = [];
    _assignedReports = [];
    _screenTime = createEmptyScreenTime();
    _currentlyActiveChatId = null;
    _wallpaper = kInitialWallpaper;
    _userWallpaper = kInitialWallpaper;

    _localMediaUrlCache.clear();
    secureStorage.clearSecureStorageSession();
    clearRateLimitHistory();

    _notify();
  }

  void _teardownListeners() {
    for (final sub in _coreSubscriptions) {
      sub.cancel();
    }
    _coreSubscriptions.clear();

    for (final sub in _customerMsgSubs.values) {
      sub.cancel();
    }
    _customerMsgSubs.clear();

    for (final sub in _groupMsgSubs.values) {
      sub.cancel();
    }
    _groupMsgSubs.clear();

    for (final sub in _groupMemberSubs.values) {
      sub.cancel();
    }
    _groupMemberSubs.clear();

    _screenTimeSaveTimer?.cancel();
    _screenTimeSaveTimer = null;

    for (final timer in _typingIdleTimers.values) {
      timer.cancel();
    }
    _typingIdleTimers.clear();
    _localTypingActive.clear();
    _lastTypingWriteMs.clear();
    _typingExpiryTimer?.cancel();
    _typingExpiryTimer = null;
    _markingReadMessageIds.clear();
  }

  Future<void> _ensureUserDocument(
    String uid,
    String name,
    String email,
    String photoURL,
  ) async {
    final userRef = _db.collection('users').doc(uid);
    final snap = await userRef.get();

    if (!snap.exists) {
      await userRef.set({
        'uid': uid,
        'name': _clampString(name.isNotEmpty ? name : 'SmartFit Member', 120),
        'email': _clampString(email, 160),
        'phone': '',
        'photoURL': _clampString(photoURL, 280000),
        'bio': '',
        'wellnessGoal': '',
        'country': 'United States',
        'countryCode': 'US',
        'countryFlag': '🇺🇸',
        'language': 'English',
        'languageCode': 'en',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final data = snap.data();
      if (data != null) {
        _applyUserDocData(data);
      }
    }
    _userDocReady = true;
  }

  void _applyUserDocData(Map<String, dynamic> data) {
    _user = _user.copyWith(
      id: data['uid'] is String ? data['uid'] as String : _user.id,
      name: data['name'] is String
          ? sanitizeText(data['name'], 120)
          : _user.name,
      email: data['email'] is String
          ? sanitizeText(data['email'], 160)
          : _user.email,
      phone: data['phone'] is String
          ? sanitizePhone(data['phone'])
          : _user.phone,
      avatar: data['photoURL'] is String
          ? sanitizeMediaUrl(data['photoURL'], MediaUrlContext.avatar)
          : _user.avatar,
      bio: data['bio'] is String ? sanitizeText(data['bio'], 400, true) : '',
      wellnessGoal: data['wellnessGoal'] is String
          ? sanitizeText(data['wellnessGoal'], 200)
          : '',
      country: data['country'] is String
          ? sanitizeText(data['country'], 80)
          : _user.country,
      countryCode: data['countryCode'] is String
          ? sanitizeText(data['countryCode'], 10)
          : _user.countryCode,
      countryFlag: data['countryFlag'] is String
          ? sanitizeText(data['countryFlag'], 16)
          : _user.countryFlag,
      language: data['language'] is String
          ? sanitizeText(data['language'], 60)
          : _user.language,
      languageCode: data['languageCode'] is String
          ? sanitizeText(data['languageCode'], 16)
          : _user.languageCode,
    );

    if (data['wallpaperType'] is String) {
      final rawCustomUrl = data['wallpaperCustomImageUrl'] is String
          ? sanitizeMediaUrl(
              data['wallpaperCustomImageUrl'],
              MediaUrlContext.wallpaper,
            )
          : '';
      final safeCustomWallpaper =
          rawCustomUrl.isNotEmpty ? rawCustomUrl : null;
      final rawType = data['wallpaperType'] as String;
      final resolvedType = (rawType == 'custom' && safeCustomWallpaper == null)
          ? WallpaperType.preset
          : WallpaperType.fromString(rawType);

      final syncedWallpaper = ChatWallpaperConfig(
        type: resolvedType,
        presetId: data['wallpaperPresetId'] is String
            ? sanitizeText(data['wallpaperPresetId'], 40)
            : 'botanical',
        customImageUrl: safeCustomWallpaper,
        dimLevel: data['wallpaperDimLevel'] is num
            ? (data['wallpaperDimLevel'] as num).toDouble()
            : 35,
        blur: data['wallpaperBlur'] is num
            ? (data['wallpaperBlur'] as num).toDouble()
            : 0,
      );

      if (_role == AppUserRole.admin) {
        _wallpaper = syncedWallpaper;
      } else {
        _userWallpaper = syncedWallpaper;
      }
    }
  }

  Future<void> _ensureAdminDocuments(
    String uid,
    String name,
    String email,
    String photoURL,
  ) async {
    final adminRef = _db.collection('admins').doc(uid);
    final adminSnap = await adminRef.get();
    if (!adminSnap.exists) {
      await adminRef.set({
        'uid': uid,
        'email': _clampString(email, 160),
        'name': _clampString(name.isNotEmpty ? name : 'Admin', 120),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final coachRef = _db.collection('coachProfile').doc('primary');
    final coachSnap = await coachRef.get();
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (!coachSnap.exists) {
      await coachRef.set({
        'uid': uid,
        'displayName': 'Sir',
        'actualName': _clampString(
          _user.name.isNotEmpty
              ? _user.name
              : (name.isNotEmpty ? name : 'SmartFit Coach'),
          120,
        ),
        'phone': _clampString(_user.phone, 40),
        'photoURL': _clampString(
          _user.avatar.isNotEmpty ? _user.avatar : photoURL,
          280000,
        ),
        'isOnline': true,
        'lastActiveAt': nowMs,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final existing = coachSnap.data() ?? <String, dynamic>{};
      _coachProfile = CoachProfileDoc(
        uid: existing['uid'] is String ? existing['uid'] as String : uid,
        displayName: existing['displayName'] is String
            ? existing['displayName'] as String
            : 'Sir',
        actualName: existing['actualName'] is String
            ? existing['actualName'] as String
            : _user.name,
        phone:
            existing['phone'] is String ? existing['phone'] as String : '',
        photoURL: existing['photoURL'] is String
            ? existing['photoURL'] as String
            : '',
        isOnline: true,
        lastActiveAt: nowMs,
      );
      await coachRef.update({
        'isOnline': true,
        'lastActiveAt': nowMs,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _ensureCustomerDocument(
    String uid,
    String name,
    String email,
    String photoURL,
  ) async {
    final customerRef = _db.collection('customers').doc(uid);
    final snap = await customerRef.get();

    if (!snap.exists) {
      final safeName =
          _clampString(name.isNotEmpty ? name : 'SmartFit Member', 120);
      await customerRef.set({
        'id': uid,
        'uid': uid,
        'savedName': safeName,
        'actualName': safeName,
        'phone': sanitizePhone(_user.phone),
        'email': _clampString(email, 160),
        'avatar': _clampString(
          sanitizeMediaUrl(
            _user.avatar.isNotEmpty ? _user.avatar : photoURL,
            MediaUrlContext.avatar,
          ),
          280000,
        ),
        'bio': _clampString(_user.bio, 400, true),
        'isCustomer': true,
        'isBlocked': false,
        'isPinned': false,
        'pinnedAt': 0,
        'isOnline': true,
        'lastSeen': 'Active now',
        'lastMessage': 'Connected with Sir',
        'lastMessageTime': _formatNowTime(),
        'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        'unreadByAdmin': 0,
        'unreadByUser': 0,
        'disappearingEnabled': false,
        'disappearingSeconds': 0,
        'disappearingLabel': 'Off',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final data = snap.data() ?? <String, dynamic>{};
      if (data['isBlocked'] != true) {
        // Preserve Admin's custom savedName: customer only syncs actualName, phone, avatar, bio, and presence
        final nextActualName = _user.name.isNotEmpty
            ? _user.name
            : (data['actualName'] is String
                ? data['actualName'] as String
                : name);
        final nextPhone = _user.phone.isNotEmpty
            ? _user.phone
            : (data['phone'] is String ? data['phone'] as String : '');
        final nextAvatar = _user.avatar.isNotEmpty
            ? _user.avatar
            : (data['avatar'] is String ? data['avatar'] as String : '');
        final nextBio = _user.bio.isNotEmpty
            ? _user.bio
            : (data['bio'] is String ? data['bio'] as String : '');

        await customerRef.update({
          'actualName': _clampString(nextActualName, 120),
          'phone': sanitizePhone(nextPhone),
          'avatar': _clampString(
            sanitizeMediaUrl(nextAvatar, MediaUrlContext.avatar),
            280000,
          ),
          'bio': _clampString(nextBio, 400, true),
          'isOnline': true,
          'lastSeen': 'Active now',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    _customerDocReady = true;
  }

  // =========================================================================
  // USER PROFILE & WALLPAPER
  // =========================================================================

  UserProfile getUser() => _user;

  AppUserRole getCurrentRole() => _role;

  UserProfile updateUser({
    String? name,
    String? phone,
    String? bio,
    String? wellnessGoal,
    String? avatar,
    String? country,
    String? countryCode,
    String? countryFlag,
    String? language,
    String? languageCode,
  }) {
    if (!checkRateLimit('profile', _firebaseUid, 15, 60000)) {
      return _user;
    }

    String? safeName;
    if (name != null) {
      final trimmed = name.trim();
      safeName = _clampString(
        trimmed.isNotEmpty ? trimmed : 'SmartFit Member',
        120,
      );
    }

    String? safeAvatar;
    if (avatar != null) {
      final sanitized = sanitizeMediaUrl(avatar, MediaUrlContext.avatar);
      safeAvatar = sanitized.length > 280000 ? '' : sanitized;
    }

    _user = _user.copyWith(
      name: safeName,
      phone: phone != null ? sanitizePhone(phone) : null,
      bio: bio != null ? _clampString(bio, 400, true) : null,
      wellnessGoal:
          wellnessGoal != null ? _clampString(wellnessGoal, 200) : null,
      avatar: safeAvatar,
      country: country != null ? _clampString(country, 80) : null,
      countryCode: countryCode != null ? _clampString(countryCode, 10) : null,
      countryFlag: countryFlag != null ? _clampString(countryFlag, 16) : null,
      language: language != null ? _clampString(language, 60) : null,
      languageCode:
          languageCode != null ? _clampString(languageCode, 16) : null,
    );
    _notify();

    final uid = _firebaseUid;
    if (uid == null) return _user;

    _guardWrite(
      _db.collection('users').doc(uid).update({
        'name': _clampString(
          _user.name.isNotEmpty ? _user.name : 'SmartFit Member',
          120,
        ),
        'phone': sanitizePhone(_user.phone),
        'photoURL': _clampString(
          sanitizeMediaUrl(_user.avatar, MediaUrlContext.avatar),
          280000,
        ),
        'bio': _clampString(_user.bio, 400, true),
        'wellnessGoal': _clampString(_user.wellnessGoal, 200),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      'users/$uid',
    );

    if (_role == AppUserRole.admin) {
      _guardWrite(
        _db.collection('coachProfile').doc('primary').update({
          'actualName': _clampString(
            _user.name.isNotEmpty ? _user.name : 'SmartFit Coach',
            120,
          ),
          'phone': sanitizePhone(_user.phone),
          'photoURL': _clampString(
            sanitizeMediaUrl(_user.avatar, MediaUrlContext.avatar),
            280000,
          ),
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        OperationType.update,
        'coachProfile/primary',
      );
    } else if (_customerDocReady) {
      final existingCustomer = _contacts.isNotEmpty ? _contacts[0] : null;
      if (existingCustomer == null || !existingCustomer.isBlocked) {
        // Never overwrite Admin's custom savedName on /customers/{uid}
        _guardWrite(
          _db.collection('customers').doc(uid).update({
            'actualName': _clampString(
              _user.name.isNotEmpty ? _user.name : 'SmartFit Member',
              120,
            ),
            'phone': sanitizePhone(_user.phone),
            'avatar': _clampString(
              sanitizeMediaUrl(_user.avatar, MediaUrlContext.avatar),
              280000,
            ),
            'bio': _clampString(_user.bio, 400, true),
            'isOnline': true,
            'lastSeen': 'Active now',
            'updatedAt': FieldValue.serverTimestamp(),
          }),
          OperationType.update,
          'customers/$uid',
        );
      }
    }

    return _user;
  }

  ChatWallpaperConfig getChatWallpaper() => _wallpaper;

  ChatWallpaperConfig setChatWallpaper({
    WallpaperType? type,
    String? presetId,
    String? customImageUrl,
    bool clearCustomImageUrl = false,
    double? dimLevel,
    double? blur,
  }) {
    final rawCustom = clearCustomImageUrl
        ? null
        : (customImageUrl != null
            ? (() {
                final clean = sanitizeMediaUrl(
                  customImageUrl,
                  MediaUrlContext.wallpaper,
                );
                return clean.isNotEmpty ? clean : null;
              })()
            : _wallpaper.customImageUrl);

    final candidateType = type ?? _wallpaper.type;
    final nextType = (candidateType == WallpaperType.custom && rawCustom == null)
        ? WallpaperType.preset
        : candidateType;

    _wallpaper = _wallpaper.copyWith(
      type: nextType,
      presetId: presetId ?? _wallpaper.presetId,
      customImageUrl: rawCustom,
      clearCustomImageUrl: rawCustom == null,
      dimLevel: dimLevel ?? _wallpaper.dimLevel,
      blur: blur ?? _wallpaper.blur,
    );

    saveToStorage<Map<String, dynamic>>(
      StorageKeys.wallpaper,
      _wallpaper.toJson(),
      _firebaseUid,
    );
    _persistWallpaperToFirestore(_wallpaper);
    _notify();
    return _wallpaper;
  }

  ChatWallpaperConfig getUserChatWallpaper() => _userWallpaper;

  ChatWallpaperConfig setUserChatWallpaper({
    WallpaperType? type,
    String? presetId,
    String? customImageUrl,
    bool clearCustomImageUrl = false,
    double? dimLevel,
    double? blur,
  }) {
    final rawCustom = clearCustomImageUrl
        ? null
        : (customImageUrl != null
            ? (() {
                final clean = sanitizeMediaUrl(
                  customImageUrl,
                  MediaUrlContext.wallpaper,
                );
                return clean.isNotEmpty ? clean : null;
              })()
            : _userWallpaper.customImageUrl);

    final candidateType = type ?? _userWallpaper.type;
    final nextType = (candidateType == WallpaperType.custom && rawCustom == null)
        ? WallpaperType.preset
        : candidateType;

    _userWallpaper = _userWallpaper.copyWith(
      type: nextType,
      presetId: presetId ?? _userWallpaper.presetId,
      customImageUrl: rawCustom,
      clearCustomImageUrl: rawCustom == null,
      dimLevel: dimLevel ?? _userWallpaper.dimLevel,
      blur: blur ?? _userWallpaper.blur,
    );

    saveToStorage<Map<String, dynamic>>(
      StorageKeys.userWallpaper,
      _userWallpaper.toJson(),
      _firebaseUid,
    );
    _persistWallpaperToFirestore(_userWallpaper);
    _notify();
    return _userWallpaper;
  }

  void _persistWallpaperToFirestore(ChatWallpaperConfig cfg) {
    final uid = _firebaseUid;
    if (uid == null || !_userDocReady) return;

    final safeCustomUrl = _clampString(
      sanitizeMediaUrl(
        cfg.customImageUrl ?? '',
        MediaUrlContext.wallpaper,
      ),
      280000,
    );

    final resolvedType =
        (cfg.type == WallpaperType.custom && safeCustomUrl.isEmpty)
            ? WallpaperType.preset.value
            : cfg.type.value;

    _guardWrite(
      _db.collection('users').doc(uid).update({
        'wallpaperType': resolvedType,
        'wallpaperPresetId': _clampString(cfg.presetId ?? 'botanical', 40),
        'wallpaperCustomImageUrl': safeCustomUrl,
        'wallpaperDimLevel': cfg.dimLevel.round().clamp(0, 100),
        'wallpaperBlur': cfg.blur.round().clamp(0, 40),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      OperationType.update,
      'users/$uid',
    );
  }
}

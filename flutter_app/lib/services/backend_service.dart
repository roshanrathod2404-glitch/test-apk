import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../firebase_service.dart';
import '../models/app_types.dart';
import '../utils/security.dart';
import 'secure_storage.dart';
import 'store.dart';

part 'backend_session_service.dart';
part 'backend_listeners_service.dart';
part 'backend_presence_typing_service.dart';
part 'backend_chats_service.dart';
part 'backend_reminders_reports_service.dart';
part 'backend_screentime_service.dart';

class CoachProfileDoc {
  final String uid;
  final String displayName;
  final String actualName;
  final String phone;
  final String photoURL;
  final bool isOnline;
  final int lastActiveAt;

  const CoachProfileDoc({
    required this.uid,
    required this.displayName,
    required this.actualName,
    required this.phone,
    required this.photoURL,
    required this.isOnline,
    required this.lastActiveAt,
  });

  CoachProfileDoc copyWith({
    String? uid,
    String? displayName,
    String? actualName,
    String? phone,
    String? photoURL,
    bool? isOnline,
    int? lastActiveAt,
  }) {
    return CoachProfileDoc(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      actualName: actualName ?? this.actualName,
      phone: phone ?? this.phone,
      photoURL: photoURL ?? this.photoURL,
      isOnline: isOnline ?? this.isOnline,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }
}

class ReportMediaPayload {
  final MediaType type;
  final String url;
  final String name;
  final String size;

  const ReportMediaPayload({
    required this.type,
    required this.url,
    required this.name,
    required this.size,
  });
}

class ClearChatResult {
  final int deletedCount;
  final int remainingCount;

  const ClearChatResult({
    required this.deletedCount,
    required this.remainingCount,
  });
}

final RegExp _validIdRegex = RegExp(r'^[a-zA-Z0-9_-]{1,128}$');
final Random _idRandom = Random();

String _randomToken([int length = 5]) {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(
    length,
    (_) => chars[_idRandom.nextInt(chars.length)],
  ).join();
}

String _sanitizeId(String raw, String prefix) {
  final stripped = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  final cleaned = stripped.length > 100 ? stripped.substring(0, 100) : stripped;
  if (_validIdRegex.hasMatch(cleaned)) return cleaned;
  return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_${_randomToken(5)}';
}

int _resolveMessageCreatedAtMs(
  Map<String, dynamic> d,
  String msgId, [
  int? cachedCreatedAtMs,
]) {
  final ts = d['createdAt'];
  if (ts is Timestamp) return ts.millisecondsSinceEpoch;
  if (ts is num) return ts.toInt();
  if (cachedCreatedAtMs != null && cachedCreatedAtMs > 0) {
    return cachedCreatedAtMs;
  }
  final match = RegExp(r'^m_(\d+)_').firstMatch(msgId);
  if (match != null) {
    final parsed = int.tryParse(match.group(1)!);
    if (parsed != null && parsed > 0) return parsed;
  }
  return DateTime.now().millisecondsSinceEpoch;
}

String _formatNowTime() {
  return DateFormat.jm().format(DateTime.now());
}

String _clampString(Object? val, int maxLen, [bool allowNewlines = false]) {
  return sanitizeText(val, maxLen, allowNewlines);
}

class SmartFitBackendService extends ChangeNotifier {
  SmartFitBackendService._() {
    _purgeTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _purgeExpiredMessagesLocal(),
    );
  }

  static final SmartFitBackendService instance = SmartFitBackendService._();

  FirebaseFirestore get _db => firebaseService.db;

  String? _firebaseUid;
  AppUserRole _role = AppUserRole.standard;
  bool _userDocReady = false;
  bool _customerDocReady = false;
  bool _screenTimeDocExists = false;

  UserProfile _user = const UserProfile(
    id: '',
    name: '',
    email: '',
    role: AppUserRole.standard,
    phone: '',
    avatar: '',
    bio: '',
    wellnessGoal: '',
    country: 'United States',
    countryCode: 'US',
    countryFlag: '🇺🇸',
    language: 'English',
    languageCode: 'en',
  );

  CoachProfileDoc _coachProfile = const CoachProfileDoc(
    uid: '',
    displayName: 'Sir',
    actualName: 'SmartFit Coach',
    phone: '',
    photoURL: '',
    isOnline: false,
    lastActiveAt: 0,
  );

  List<Contact> _contacts = [];
  List<ChatGroup> _groups = [];
  final Map<String, List<ChatMessage>> _customerMessagesMap = {};
  final Map<String, List<ChatMessage>> _groupMessagesMap = {};
  List<WellnessReminder> _reminders = [];
  List<AssignedReport> _assignedReports = [];
  UserScreenTimeState _screenTime = createEmptyScreenTime();

  ChatWallpaperConfig _wallpaper = _loadWallpaperSync(StorageKeys.wallpaper);
  ChatWallpaperConfig _userWallpaper =
      _loadWallpaperSync(StorageKeys.userWallpaper);

  // In-memory cache for oversized media URLs that exceed Firestore string caps
  final Map<String, String> _localMediaUrlCache = {};

  String? _currentlyActiveChatId;

  // Firestore real-time stream subscriptions
  final List<StreamSubscription<dynamic>> _coreSubscriptions = [];
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _customerMsgSubs = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _groupMsgSubs = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _groupMemberSubs = {};
  final Map<String, List<String>> _groupMembersCache = {};

  Timer? _purgeTimer;
  Timer? _screenTimeSaveTimer;
  bool _dirtyScreenTime = false;

  // Real-time typing indicator tracking (throttled writes + idle auto-clear)
  static const int _kTypingThrottleMs = 3000;
  static const int _kTypingIdleClearMs = 2800;
  static const int _kTypingStaleCutoffMs = 10000;
  final Map<String, bool> _localTypingActive = {};
  final Map<String, int> _lastTypingWriteMs = {};
  final Map<String, Timer> _typingIdleTimers = {};
  Timer? _typingExpiryTimer;
  final Set<String> _markingReadMessageIds = {};

  static ChatWallpaperConfig _loadWallpaperSync(String key, [String? uid]) {
    final raw = loadFromStorage<dynamic>(key, kInitialWallpaper, uid);
    if (raw is ChatWallpaperConfig) return raw;
    if (raw is Map) {
      return ChatWallpaperConfig.fromJson(Map<String, dynamic>.from(raw));
    }
    return kInitialWallpaper;
  }

  /// Compatibility helper mirroring TS `backendService.subscribe(fn)` alongside `ChangeNotifier`.
  VoidCallback subscribe(VoidCallback callback) {
    addListener(callback);
    return () => removeListener(callback);
  }

  void _notify() {
    notifyListeners();
  }

  void _guardWrite(Future<void> future, OperationType op, String path) {
    future.catchError((Object err) {
      firebaseService.handleFirestoreError(err, op, path);
    });
  }
}

final backendService = SmartFitBackendService.instance;

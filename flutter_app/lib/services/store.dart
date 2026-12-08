import '../models/app_types.dart';
import 'secure_storage.dart';

class StorageKeys {
  StorageKeys._();

  static const String wallpaper = 'smartfit_chat_wallpaper';
  static const String userWallpaper = 'smartfit_user_chat_wallpaper';
  static const String lastActiveChat = 'smartfit_last_active_chat';
}

// Verified coach/admin whitelist (keep in sync with firestore.rules).
const List<String> kAdminWhitelistEmails = [
  'roshanrathod2404@gmail.com',
];

bool isUserAdminRole(String email) {
  if (email.isEmpty) return false;
  final normalized = email.trim().toLowerCase();
  return kAdminWhitelistEmails.any(
    (adminEmail) => adminEmail.toLowerCase() == normalized,
  );
}

const ChatWallpaperConfig kInitialWallpaper = ChatWallpaperConfig(
  type: WallpaperType.preset,
  presetId: 'botanical',
  dimLevel: 35,
  blur: 0,
);

T loadFromStorage<T>(String key, T defaultValue, [String? uid]) {
  try {
    return secureStorage.getSecureItemSync<T>(key, defaultValue, uid);
  } catch (_) {
    return defaultValue;
  }
}

void saveToStorage<T>(String key, T value, [String? uid]) {
  try {
    secureStorage.setSecureItem<T>(key, value, uid);
  } catch (_) {
    // Ignore storage errors
  }
}

String formatAdminLastSeen(AdminActivityState activity, [int? nowMsOverride]) {
  final nowMs = nowMsOverride ?? DateTime.now().millisecondsSinceEpoch;
  if (activity.isOnline) {
    return 'Active now';
  }
  if (activity.lastActiveAt <= 0) {
    return 'Offline';
  }

  final lastMs =
      activity.lastActiveAt < nowMs ? activity.lastActiveAt : nowMs;
  final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
  final last = DateTime.fromMillisecondsSinceEpoch(lastMs);

  final startOfToday =
      DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
  final startOfYesterday =
      DateTime(now.year, now.month, now.day - 1).millisecondsSinceEpoch;

  if (lastMs < startOfToday) {
    if (lastMs >= startOfYesterday) {
      return 'Active yesterday';
    }
    final startOfLastDay =
        DateTime(last.year, last.month, last.day).millisecondsSinceEpoch;
    final rawDiff = ((startOfToday - startOfLastDay) / 86400000).round();
    final diffDays = rawDiff < 2 ? 2 : rawDiff;
    return 'Active $diffDays days ago';
  }

  final diffMs = (nowMs - lastMs) < 0 ? 0 : (nowMs - lastMs);
  final diffMins = diffMs ~/ 60000;
  if (diffMins < 60) {
    return 'Active ${diffMins < 1 ? 1 : diffMins}m ago';
  }

  final diffHours = diffMs ~/ 3600000;
  return 'Active ${diffHours}h ago';
}

String getTodayDateKey() {
  final now = DateTime.now();
  final y = now.year.toString();
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

UserScreenTimeState createEmptyScreenTime() {
  return UserScreenTimeState(
    dateKey: getTodayDateKey(),
    totalSecondsToday: 0,
    dailyLimitMinutes: 45,
    dailyScreenGoalMinutes: 240,
    focusReminderEnabled: true,
    breakdownSeconds: const ScreenTimeBreakdown(
      dashboard: 0,
      reports: 0,
      chat: 0,
    ),
  );
}

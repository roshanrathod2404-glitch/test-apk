enum AppUserRole {
  admin('admin'),
  standard('standard');

  final String value;
  const AppUserRole(this.value);

  static AppUserRole fromString(String? raw) {
    return raw == 'admin' ? AppUserRole.admin : AppUserRole.standard;
  }
}

class AdminActivityState {
  final bool isOnline;
  final int lastActiveAt;

  const AdminActivityState({
    required this.isOnline,
    required this.lastActiveAt,
  });

  factory AdminActivityState.fromJson(Map<String, dynamic> json) {
    return AdminActivityState(
      isOnline: json['isOnline'] == true,
      lastActiveAt: (json['lastActiveAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'isOnline': isOnline,
        'lastActiveAt': lastActiveAt,
      };
}

class UserProfile {
  final String id;
  final String name;
  final String email;
  final AppUserRole? role;
  final String phone;
  final String avatar;
  final String bio;
  final String wellnessGoal;
  final String? country;
  final String? countryCode;
  final String? countryFlag;
  final String? language;
  final String? languageCode;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    required this.phone,
    required this.avatar,
    required this.bio,
    required this.wellnessGoal,
    this.country,
    this.countryCode,
    this.countryFlag,
    this.language,
    this.languageCode,
  });

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    AppUserRole? role,
    String? phone,
    String? avatar,
    String? bio,
    String? wellnessGoal,
    String? country,
    String? countryCode,
    String? countryFlag,
    String? language,
    String? languageCode,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      wellnessGoal: wellnessGoal ?? this.wellnessGoal,
      country: country ?? this.country,
      countryCode: countryCode ?? this.countryCode,
      countryFlag: countryFlag ?? this.countryFlag,
      language: language ?? this.language,
      languageCode: languageCode ?? this.languageCode,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? json['uid']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role'] != null ? AppUserRole.fromString(json['role']?.toString()) : null,
      phone: json['phone']?.toString() ?? '',
      avatar: json['avatar']?.toString() ?? json['photoURL']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      wellnessGoal: json['wellnessGoal']?.toString() ?? '',
      country: json['country']?.toString(),
      countryCode: json['countryCode']?.toString(),
      countryFlag: json['countryFlag']?.toString(),
      language: json['language']?.toString(),
      languageCode: json['languageCode']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        if (role != null) 'role': role!.value,
        'phone': phone,
        'avatar': avatar,
        'bio': bio,
        'wellnessGoal': wellnessGoal,
        if (country != null) 'country': country,
        if (countryCode != null) 'countryCode': countryCode,
        if (countryFlag != null) 'countryFlag': countryFlag,
        if (language != null) 'language': language,
        if (languageCode != null) 'languageCode': languageCode,
      };
}

class DisappearingConfig {
  final bool enabled;
  final int durationSeconds;
  final String label;
  final int? updatedAt;

  const DisappearingConfig({
    required this.enabled,
    required this.durationSeconds,
    required this.label,
    this.updatedAt,
  });

  factory DisappearingConfig.fromJson(Map<String, dynamic> json) {
    return DisappearingConfig(
      enabled: json['enabled'] == true,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      label: json['label']?.toString() ?? 'Off',
      updatedAt: (json['updatedAt'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'durationSeconds': durationSeconds,
        'label': label,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };
}

class Contact {
  final String id;
  final String? uid;
  final String savedName;
  final String actualName;
  final String phone;
  final String email;
  final String avatar;
  final String bio;
  final bool isBlocked;
  final String lastSeen;
  final int unreadCount;
  final String? lastMessage;
  final String? lastMessageTime;
  final bool isOnline;
  final DisappearingConfig? disappearingConfig;
  final bool? isCustomer;
  final bool? isPinned;
  final int? pinnedAt;
  final int? lastActivityAt;
  final bool isUserTyping;
  final int userTypingAt;
  final bool isAdminTyping;
  final int adminTypingAt;

  const Contact({
    required this.id,
    this.uid,
    required this.savedName,
    required this.actualName,
    required this.phone,
    required this.email,
    required this.avatar,
    required this.bio,
    required this.isBlocked,
    required this.lastSeen,
    required this.unreadCount,
    this.lastMessage,
    this.lastMessageTime,
    required this.isOnline,
    this.disappearingConfig,
    this.isCustomer,
    this.isPinned,
    this.pinnedAt,
    this.lastActivityAt,
    this.isUserTyping = false,
    this.userTypingAt = 0,
    this.isAdminTyping = false,
    this.adminTypingAt = 0,
  });

  Contact copyWith({
    String? id,
    String? uid,
    String? savedName,
    String? actualName,
    String? phone,
    String? email,
    String? avatar,
    String? bio,
    bool? isBlocked,
    String? lastSeen,
    int? unreadCount,
    String? lastMessage,
    String? lastMessageTime,
    bool? isOnline,
    DisappearingConfig? disappearingConfig,
    bool clearDisappearingConfig = false,
    bool? isCustomer,
    bool? isPinned,
    int? pinnedAt,
    int? lastActivityAt,
    bool? isUserTyping,
    int? userTypingAt,
    bool? isAdminTyping,
    int? adminTypingAt,
  }) {
    return Contact(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      savedName: savedName ?? this.savedName,
      actualName: actualName ?? this.actualName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      avatar: avatar ?? this.avatar,
      bio: bio ?? this.bio,
      isBlocked: isBlocked ?? this.isBlocked,
      lastSeen: lastSeen ?? this.lastSeen,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      isOnline: isOnline ?? this.isOnline,
      disappearingConfig:
          clearDisappearingConfig ? null : (disappearingConfig ?? this.disappearingConfig),
      isCustomer: isCustomer ?? this.isCustomer,
      isPinned: isPinned ?? this.isPinned,
      pinnedAt: pinnedAt ?? this.pinnedAt,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      isUserTyping: isUserTyping ?? this.isUserTyping,
      userTypingAt: userTypingAt ?? this.userTypingAt,
      isAdminTyping: isAdminTyping ?? this.isAdminTyping,
      adminTypingAt: adminTypingAt ?? this.adminTypingAt,
    );
  }
}

enum MediaType {
  image('image'),
  video('video'),
  pdf('pdf'),
  audio('audio'),
  document('document'),
  file('file');

  final String value;
  const MediaType(this.value);

  static MediaType fromString(String? raw) {
    return MediaType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => MediaType.image,
    );
  }
}

class SharedMedia {
  final String id;
  final String chatId;
  final String senderId; // 'me' or contactId
  final MediaType type;
  final String url;
  final String name;
  final String size;
  final String timestamp;
  final int? pageCount;
  final int? durationSec;
  final List<double>? waveform;
  final String? mimeType;

  const SharedMedia({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.type,
    required this.url,
    required this.name,
    required this.size,
    required this.timestamp,
    this.pageCount,
    this.durationSec,
    this.waveform,
    this.mimeType,
  });

  SharedMedia copyWith({
    String? id,
    String? chatId,
    String? senderId,
    MediaType? type,
    String? url,
    String? name,
    String? size,
    String? timestamp,
    int? pageCount,
    int? durationSec,
    List<double>? waveform,
    String? mimeType,
  }) {
    return SharedMedia(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      type: type ?? this.type,
      url: url ?? this.url,
      name: name ?? this.name,
      size: size ?? this.size,
      timestamp: timestamp ?? this.timestamp,
      pageCount: pageCount ?? this.pageCount,
      durationSec: durationSec ?? this.durationSec,
      waveform: waveform ?? this.waveform,
      mimeType: mimeType ?? this.mimeType,
    );
  }
}

enum MessageStatus {
  sent('sent'),
  delivered('delivered'),
  read('read');

  final String value;
  const MessageStatus(this.value);

  static MessageStatus fromString(String? raw) {
    return MessageStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => MessageStatus.sent,
    );
  }
}

class MessageReplyTo {
  final String id;
  final String text;
  final String senderName;

  const MessageReplyTo({
    required this.id,
    required this.text,
    required this.senderName,
  });

  factory MessageReplyTo.fromJson(Map<String, dynamic> json) {
    return MessageReplyTo(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'senderName': senderName,
      };
}

class ChatMessage {
  final String id;
  final String chatId;
  final String senderId; // 'me' or contactId or 'system'
  final String? senderUid;
  final String? senderName;
  final String? senderAvatar;
  final String text;
  final String timestamp;
  final int? createdAtMs;
  final bool isStarred;
  final MessageStatus status;
  final SharedMedia? media;
  final MessageReplyTo? replyTo;
  final Map<String, int>? reactions;
  final int? expiresAt;
  final bool? isDisappearing;
  final bool? isPinned;
  final bool? isDeletedForEveryone;

  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    this.senderUid,
    this.senderName,
    this.senderAvatar,
    required this.text,
    required this.timestamp,
    this.createdAtMs,
    required this.isStarred,
    required this.status,
    this.media,
    this.replyTo,
    this.reactions,
    this.expiresAt,
    this.isDisappearing,
    this.isPinned,
    this.isDeletedForEveryone,
  });

  ChatMessage copyWith({
    String? id,
    String? chatId,
    String? senderId,
    String? senderUid,
    String? senderName,
    String? senderAvatar,
    String? text,
    String? timestamp,
    int? createdAtMs,
    bool? isStarred,
    MessageStatus? status,
    SharedMedia? media,
    bool clearMedia = false,
    MessageReplyTo? replyTo,
    Map<String, int>? reactions,
    int? expiresAt,
    bool? isDisappearing,
    bool? isPinned,
    bool? isDeletedForEveryone,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      senderUid: senderUid ?? this.senderUid,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      isStarred: isStarred ?? this.isStarred,
      status: status ?? this.status,
      media: clearMedia ? null : (media ?? this.media),
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
      expiresAt: expiresAt ?? this.expiresAt,
      isDisappearing: isDisappearing ?? this.isDisappearing,
      isPinned: isPinned ?? this.isPinned,
      isDeletedForEveryone: isDeletedForEveryone ?? this.isDeletedForEveryone,
    );
  }
}

class ChatGroup {
  final String id;
  final String name;
  final String avatar;
  final String description;
  final List<String> memberIds;
  final String createdBy;
  final String createdAt;
  final int unreadCount;
  final String? lastMessage;
  final String? lastMessageTime;

  const ChatGroup({
    required this.id,
    required this.name,
    required this.avatar,
    required this.description,
    required this.memberIds,
    required this.createdBy,
    required this.createdAt,
    required this.unreadCount,
    this.lastMessage,
    this.lastMessageTime,
  });

  ChatGroup copyWith({
    String? id,
    String? name,
    String? avatar,
    String? description,
    List<String>? memberIds,
    String? createdBy,
    String? createdAt,
    int? unreadCount,
    String? lastMessage,
    String? lastMessageTime,
  }) {
    return ChatGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      description: description ?? this.description,
      memberIds: memberIds ?? this.memberIds,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
    );
  }
}

enum ReminderCategory {
  water('water'),
  stretch('stretch'),
  mindfulness('mindfulness'),
  nutrition('nutrition'),
  sleep('sleep'),
  workout('workout');

  final String value;
  const ReminderCategory(this.value);

  static ReminderCategory fromString(String? raw) {
    return ReminderCategory.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => ReminderCategory.water,
    );
  }
}

enum ReminderPeriod {
  am('AM'),
  pm('PM');

  final String value;
  const ReminderPeriod(this.value);

  static ReminderPeriod fromString(String? raw) {
    return raw == 'PM' ? ReminderPeriod.pm : ReminderPeriod.am;
  }
}

class WellnessReminder {
  final String id;
  final String title;
  final ReminderCategory category;
  final String time;
  final ReminderPeriod period;
  final List<String> repeatDays;
  final bool isEnabled;
  final String? notes;

  const WellnessReminder({
    required this.id,
    required this.title,
    required this.category,
    required this.time,
    required this.period,
    required this.repeatDays,
    required this.isEnabled,
    this.notes,
  });

  WellnessReminder copyWith({
    String? id,
    String? title,
    ReminderCategory? category,
    String? time,
    ReminderPeriod? period,
    List<String>? repeatDays,
    bool? isEnabled,
    String? notes,
  }) {
    return WellnessReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      time: time ?? this.time,
      period: period ?? this.period,
      repeatDays: repeatDays ?? this.repeatDays,
      isEnabled: isEnabled ?? this.isEnabled,
      notes: notes ?? this.notes,
    );
  }
}

enum WallpaperType {
  preset('preset'),
  custom('custom'),
  defaultWall('default');

  final String value;
  const WallpaperType(this.value);

  static WallpaperType fromString(String? raw) {
    return WallpaperType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => WallpaperType.preset,
    );
  }
}

class ChatWallpaperConfig {
  final WallpaperType type;
  final String? presetId;
  final String? customImageUrl;
  final double dimLevel; // 0 to 100
  final double blur; // 0 to 40

  const ChatWallpaperConfig({
    required this.type,
    this.presetId,
    this.customImageUrl,
    required this.dimLevel,
    required this.blur,
  });

  factory ChatWallpaperConfig.fromJson(Map<String, dynamic> json) {
    return ChatWallpaperConfig(
      type: WallpaperType.fromString(json['type']?.toString()),
      presetId: json['presetId']?.toString(),
      customImageUrl: json['customImageUrl']?.toString(),
      dimLevel: (json['dimLevel'] as num?)?.toDouble() ?? 35,
      blur: (json['blur'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.value,
        if (presetId != null) 'presetId': presetId,
        if (customImageUrl != null) 'customImageUrl': customImageUrl,
        'dimLevel': dimLevel,
        'blur': blur,
      };

  ChatWallpaperConfig copyWith({
    WallpaperType? type,
    String? presetId,
    String? customImageUrl,
    bool clearCustomImageUrl = false,
    double? dimLevel,
    double? blur,
  }) {
    return ChatWallpaperConfig(
      type: type ?? this.type,
      presetId: presetId ?? this.presetId,
      customImageUrl:
          clearCustomImageUrl ? null : (customImageUrl ?? this.customImageUrl),
      dimLevel: dimLevel ?? this.dimLevel,
      blur: blur ?? this.blur,
    );
  }
}

enum ReportCategory {
  bca('bca'),
  walking('walking'),
  lunch('lunch'),
  water('water'),
  vitals('vitals');

  final String value;
  const ReportCategory(this.value);

  static ReportCategory fromString(String? raw) {
    return ReportCategory.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => ReportCategory.bca,
    );
  }
}

enum ReportStatus {
  pending('pending'),
  submitted('submitted'),
  reviewed('reviewed');

  final String value;
  const ReportStatus(this.value);

  static ReportStatus fromString(String? raw) {
    return ReportStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => ReportStatus.pending,
    );
  }
}

class AssignedReport {
  final String id;
  final String? customerUid;
  final String title;
  final ReportCategory category;
  final String description;
  final String assignedBy;
  final String assignedCoachId;
  final String deadlineTime;
  final String deadlineDate;
  final String? repeatInterval;
  final bool isRepeatingReminder;
  final ReportStatus status;
  final String? submittedAt;
  final String? valueSubmitted;
  final String? attachmentName;
  final String? coachNote;
  final String? submittedByContactId;
  final String? submittedByName;
  final String? submittedByEmail;
  final SharedMedia? submittedMedia;
  final int? submittedTimestamp;

  const AssignedReport({
    required this.id,
    this.customerUid,
    required this.title,
    required this.category,
    required this.description,
    required this.assignedBy,
    required this.assignedCoachId,
    required this.deadlineTime,
    required this.deadlineDate,
    this.repeatInterval,
    required this.isRepeatingReminder,
    required this.status,
    this.submittedAt,
    this.valueSubmitted,
    this.attachmentName,
    this.coachNote,
    this.submittedByContactId,
    this.submittedByName,
    this.submittedByEmail,
    this.submittedMedia,
    this.submittedTimestamp,
  });

  AssignedReport copyWith({
    String? id,
    String? customerUid,
    String? title,
    ReportCategory? category,
    String? description,
    String? assignedBy,
    String? assignedCoachId,
    String? deadlineTime,
    String? deadlineDate,
    String? repeatInterval,
    bool? isRepeatingReminder,
    ReportStatus? status,
    String? submittedAt,
    String? valueSubmitted,
    String? attachmentName,
    String? coachNote,
    String? submittedByContactId,
    String? submittedByName,
    String? submittedByEmail,
    SharedMedia? submittedMedia,
    int? submittedTimestamp,
  }) {
    return AssignedReport(
      id: id ?? this.id,
      customerUid: customerUid ?? this.customerUid,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      assignedBy: assignedBy ?? this.assignedBy,
      assignedCoachId: assignedCoachId ?? this.assignedCoachId,
      deadlineTime: deadlineTime ?? this.deadlineTime,
      deadlineDate: deadlineDate ?? this.deadlineDate,
      repeatInterval: repeatInterval ?? this.repeatInterval,
      isRepeatingReminder: isRepeatingReminder ?? this.isRepeatingReminder,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      valueSubmitted: valueSubmitted ?? this.valueSubmitted,
      attachmentName: attachmentName ?? this.attachmentName,
      coachNote: coachNote ?? this.coachNote,
      submittedByContactId: submittedByContactId ?? this.submittedByContactId,
      submittedByName: submittedByName ?? this.submittedByName,
      submittedByEmail: submittedByEmail ?? this.submittedByEmail,
      submittedMedia: submittedMedia ?? this.submittedMedia,
      submittedTimestamp: submittedTimestamp ?? this.submittedTimestamp,
    );
  }
}

class ScreenTimeBreakdown {
  final int dashboard;
  final int reports;
  final int chat;

  const ScreenTimeBreakdown({
    required this.dashboard,
    required this.reports,
    required this.chat,
  });

  ScreenTimeBreakdown copyWith({
    int? dashboard,
    int? reports,
    int? chat,
  }) {
    return ScreenTimeBreakdown(
      dashboard: dashboard ?? this.dashboard,
      reports: reports ?? this.reports,
      chat: chat ?? this.chat,
    );
  }
}

class UserScreenTimeState {
  final String dateKey;
  final int totalSecondsToday;
  final int dailyLimitMinutes;
  final int dailyScreenGoalMinutes;
  final bool focusReminderEnabled;
  final ScreenTimeBreakdown breakdownSeconds;

  const UserScreenTimeState({
    required this.dateKey,
    required this.totalSecondsToday,
    required this.dailyLimitMinutes,
    required this.dailyScreenGoalMinutes,
    required this.focusReminderEnabled,
    required this.breakdownSeconds,
  });

  UserScreenTimeState copyWith({
    String? dateKey,
    int? totalSecondsToday,
    int? dailyLimitMinutes,
    int? dailyScreenGoalMinutes,
    bool? focusReminderEnabled,
    ScreenTimeBreakdown? breakdownSeconds,
  }) {
    return UserScreenTimeState(
      dateKey: dateKey ?? this.dateKey,
      totalSecondsToday: totalSecondsToday ?? this.totalSecondsToday,
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      dailyScreenGoalMinutes:
          dailyScreenGoalMinutes ?? this.dailyScreenGoalMinutes,
      focusReminderEnabled: focusReminderEnabled ?? this.focusReminderEnabled,
      breakdownSeconds: breakdownSeconds ?? this.breakdownSeconds,
    );
  }
}

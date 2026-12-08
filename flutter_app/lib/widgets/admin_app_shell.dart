import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import 'block_people_screen.dart';
import 'bottom_nav_bar.dart';
import 'chat_screen.dart';
import 'chat_wallpaper_screen.dart';
import 'disappearing_messages_overview_screen.dart';
import 'global_star_messages_screen.dart';
import 'image_viewer_modal.dart';
import 'main_chat_list_screen.dart';
import 'make_group_modal.dart';
import 'my_profile_screen.dart';
import 'pdf_viewer_modal.dart';
import 'person_info_screen.dart';
import 'reminders_screen.dart';
import 'settings_menu_screen.dart';

enum AdminSubScreenState {
  main,
  chat,
  personInfo,
  starMessages,
  settings,
  reminders,
  blockPeople,
  profile,
  disappearingOverview,
  wallpaper,
}

/// Strictly isolated Admin container managing chat hub, 1:1/group chats,
/// contacts, reminders, and settings sub-screens matching src/components/AdminAppShell.tsx.
class AdminAppShell extends StatefulWidget {
  final VoidCallback onLogout;

  const AdminAppShell({
    super.key,
    required this.onLogout,
  });

  @override
  State<AdminAppShell> createState() => _AdminAppShellState();
}

class _AdminAppShellState extends State<AdminAppShell> {
  AdminSubScreenState _currentScreen = AdminSubScreenState.main;
  MainNavTab _activeTab = MainNavTab.home;
  late String _lastActiveChatId;

  Contact? _activeContact;
  bool _personInfoFromChat = false;
  bool _remindersFromMain = false;
  bool _showMakeGroup = false;
  SharedMedia? _activePdf;
  ImageViewerData? _activeImage;
  int _unreadCount = 0;

  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    final adminUid = backendService.getUser().id;
    _lastActiveChatId = loadFromStorage<String>(
      StorageKeys.lastActiveChat,
      '',
      adminUid,
    );
    _updateUnread();
    _unsubscribe = backendService.subscribe(_updateUnread);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    super.dispose();
  }

  void _updateUnread() {
    if (!mounted) return;
    final contactUnread = backendService
        .getContacts()
        .fold<int>(0, (acc, c) => acc + c.unreadCount);
    final groupUnread = backendService
        .getGroups()
        .fold<int>(0, (acc, g) => acc + g.unreadCount);
    final total = contactUnread + groupUnread;
    if (total != _unreadCount) {
      setState(() => _unreadCount = total);
    }
  }

  void _syncActiveChat() {
    if (_currentScreen == AdminSubScreenState.chat &&
        _lastActiveChatId.isNotEmpty) {
      backendService.setActiveChat(_lastActiveChatId);
    } else {
      backendService.setActiveChat(null);
    }
  }

  void _handleOpenContactChat(String chatId) {
    saveToStorage(
      StorageKeys.lastActiveChat,
      chatId,
      backendService.getUser().id,
    );
    setState(() {
      _lastActiveChatId = chatId;
      _currentScreen = AdminSubScreenState.chat;
    });
    backendService.setActiveChat(chatId);
  }

  void _handleTabChange(MainNavTab newTab) {
    if (newTab == MainNavTab.chats) {
      final hasStored = _lastActiveChatId.isNotEmpty &&
          (backendService.getContactById(_lastActiveChatId) != null ||
              backendService.getGroupById(_lastActiveChatId) != null);
      final targetId = hasStored
          ? _lastActiveChatId
          : (backendService.getContacts().isNotEmpty
              ? backendService.getContacts().first.id
              : (backendService.getGroups().isNotEmpty
                  ? backendService.getGroups().first.id
                  : ''));

      if (targetId.isNotEmpty) {
        _handleOpenContactChat(targetId);
      } else {
        setState(() => _activeTab = MainNavTab.home);
      }
      return;
    }

    backendService.setActiveChat(null);
    setState(() => _activeTab = newTab);
  }

  void _handleCloseChat() {
    backendService.setActiveChat(null);
    setState(() {
      _currentScreen = AdminSubScreenState.main;
      _activeTab = MainNavTab.home;
    });
  }

  void _handleOpenPersonInfo(Contact contact, {bool fromChat = false}) {
    setState(() {
      _activeContact = contact;
      _personInfoFromChat = fromChat;
      _currentScreen = AdminSubScreenState.personInfo;
    });
    _syncActiveChat();
  }

  void _handleNavigateSettingsSection(String section) {
    final target = switch (section) {
      'reminders' => AdminSubScreenState.reminders,
      'block_people' => AdminSubScreenState.blockPeople,
      'profile' => AdminSubScreenState.profile,
      'disappearing_overview' => AdminSubScreenState.disappearingOverview,
      'wallpaper' => AdminSubScreenState.wallpaper,
      _ => AdminSubScreenState.settings,
    };
    setState(() {
      if (target == AdminSubScreenState.reminders) {
        _remindersFromMain = false;
      }
      _currentScreen = target;
    });
    _syncActiveChat();
  }

  Widget _buildActiveScreen() {
    switch (_currentScreen) {
      case AdminSubScreenState.main:
        return KeyedSubtree(
          key: const ValueKey('admin_main_hub'),
          child: Column(
            children: [
              Expanded(
                child: MainChatListScreen(
                  onOpenChat: _handleOpenContactChat,
                  onOpenPersonInfo: (contact) =>
                      _handleOpenPersonInfo(contact, fromChat: false),
                  onOpenMakeGroup: () => setState(() => _showMakeGroup = true),
                  onOpenStarMessages: () => setState(
                    () => _currentScreen = AdminSubScreenState.starMessages,
                  ),
                  onOpenSettings: () => setState(
                    () => _currentScreen = AdminSubScreenState.settings,
                  ),
                  onOpenPdf: (pdf) => setState(() => _activePdf = pdf),
                  onOpenImage: (url, title) => setState(
                    () => _activeImage = ImageViewerData(url: url, title: title),
                  ),
                  onOpenReminders: () {
                    setState(() {
                      _remindersFromMain = true;
                      _currentScreen = AdminSubScreenState.reminders;
                    });
                    _syncActiveChat();
                  },
                ),
              ),
              BottomNavBar(
                activeTab: _activeTab,
                onSelectTab: _handleTabChange,
                unreadCount: _unreadCount,
              ),
            ],
          ),
        );

      case AdminSubScreenState.chat:
        if (_lastActiveChatId.isEmpty) {
          return const SizedBox.shrink();
        }
        return KeyedSubtree(
          key: ValueKey('admin_chat_$_lastActiveChatId'),
          child: ChatScreen(
            chatId: _lastActiveChatId,
            onBack: _handleCloseChat,
            onOpenPersonInfo: (contact) =>
                _handleOpenPersonInfo(contact, fromChat: true),
            onOpenPdf: (pdf) => setState(() => _activePdf = pdf),
            onOpenImage: (url, title) => setState(
              () => _activeImage = ImageViewerData(url: url, title: title),
            ),
          ),
        );

      case AdminSubScreenState.personInfo:
        final contact = _activeContact;
        if (contact == null) return const SizedBox.shrink();
        return KeyedSubtree(
          key: ValueKey('admin_person_${contact.id}'),
          child: PersonInfoScreen(
            contact: contact,
            onBack: () {
              setState(() {
                if (_personInfoFromChat) {
                  _currentScreen = AdminSubScreenState.chat;
                } else {
                  _currentScreen = AdminSubScreenState.main;
                  _activeTab = MainNavTab.home;
                }
              });
              _syncActiveChat();
            },
            onOpenChat: _handleOpenContactChat,
            onOpenPdf: (pdf) => setState(() => _activePdf = pdf),
            onOpenImage: (url, title) => setState(
              () => _activeImage = ImageViewerData(url: url, title: title),
            ),
          ),
        );

      case AdminSubScreenState.starMessages:
        return KeyedSubtree(
          key: const ValueKey('admin_star_messages'),
          child: GlobalStarMessagesScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.main),
            onOpenChat: _handleOpenContactChat,
            onOpenPdf: (pdf) => setState(() => _activePdf = pdf),
            onOpenImage: (url, title) => setState(
              () => _activeImage = ImageViewerData(url: url, title: title),
            ),
          ),
        );

      case AdminSubScreenState.settings:
        return KeyedSubtree(
          key: const ValueKey('admin_settings'),
          child: SettingsMenuScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.main),
            onNavigate: _handleNavigateSettingsSection,
            onLogout: widget.onLogout,
          ),
        );

      case AdminSubScreenState.reminders:
        return KeyedSubtree(
          key: const ValueKey('admin_reminders'),
          child: RemindersScreen(
            onBack: () => setState(
              () => _currentScreen = _remindersFromMain
                  ? AdminSubScreenState.main
                  : AdminSubScreenState.settings,
            ),
          ),
        );

      case AdminSubScreenState.blockPeople:
        return KeyedSubtree(
          key: const ValueKey('admin_block_people'),
          child: BlockPeopleScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.settings),
          ),
        );

      case AdminSubScreenState.profile:
        return KeyedSubtree(
          key: const ValueKey('admin_profile'),
          child: MyProfileScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.settings),
          ),
        );

      case AdminSubScreenState.disappearingOverview:
        return KeyedSubtree(
          key: const ValueKey('admin_disappearing'),
          child: DisappearingMessagesOverviewScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.settings),
            onOpenChat: _handleOpenContactChat,
          ),
        );

      case AdminSubScreenState.wallpaper:
        return KeyedSubtree(
          key: const ValueKey('admin_wallpaper'),
          child: ChatWallpaperScreen(
            onBack: () =>
                setState(() => _currentScreen = AdminSubScreenState.settings),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: _buildActiveScreen(),
          ),
          if (_showMakeGroup)
            MakeGroupModal(
              onClose: () => setState(() => _showMakeGroup = false),
              onGroupCreated: (groupId) {
                setState(() => _showMakeGroup = false);
                _handleOpenContactChat(groupId);
              },
            ),
          if (_activePdf != null)
            PdfViewerModal(
              media: _activePdf,
              onClose: () => setState(() => _activePdf = null),
            ),
          if (_activeImage != null)
            ImageViewerModal(
              image: _activeImage,
              onClose: () => setState(() => _activeImage = null),
            ),
        ],
      ),
    );
  }
}

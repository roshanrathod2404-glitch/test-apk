import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'add_contact_modal.dart';
import 'chat_list_favorite_modal.dart';
import 'chat_list_search_panel.dart';
import 'chat_list_widgets.dart';
import 'profile_picture_modal.dart';
import 'skeleton_loaders.dart';

enum _ChatListTab { all, groups, customers }

/// Primary Admin chat & contacts directory with search bar, filter chips,
/// pinned-at-top contacts, group conversations, DP preview modal, and long-press menu.
class MainChatListScreen extends StatefulWidget {
  final ValueChanged<String> onOpenChat;
  final ValueChanged<Contact> onOpenPersonInfo;
  final VoidCallback onOpenMakeGroup;
  final VoidCallback onOpenStarMessages;
  final VoidCallback onOpenSettings;
  final ValueChanged<SharedMedia>? onOpenPdf;
  final void Function(String url, String title)? onOpenImage;
  final VoidCallback? onOpenReminders;

  const MainChatListScreen({
    super.key,
    required this.onOpenChat,
    required this.onOpenPersonInfo,
    required this.onOpenMakeGroup,
    required this.onOpenStarMessages,
    required this.onOpenSettings,
    this.onOpenPdf,
    this.onOpenImage,
    this.onOpenReminders,
  });

  @override
  State<MainChatListScreen> createState() => _MainChatListScreenState();
}

class _MainChatListScreenState extends State<MainChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<Contact> _contacts = const [];
  List<ChatGroup> _groups = const [];
  List<AssignedReport> _reports = const [];
  List<WellnessReminder> _reminders = const [];
  List<ChatMessage> _allMessages = const [];

  _ChatListTab _activeTab = _ChatListTab.all;
  bool _showUnreadOnly = false;
  AdminSearchFilter? _selectedSearchFilter;
  bool _isSearchActive = false;
  bool _isLoading = true;
  bool _showAddContactModal = false;
  bool _showFavoriteUsersModal = false;

  Contact? _selectedContactForMenu;
  ProfileAvatarPreviewData? _previewDpData;
  String? _toastMessage;

  Timer? _loadingTimer;
  Timer? _toastTimer;
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _reload();
    _loadingTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    });
    _unsubscribe = backendService.subscribe(_reload);
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    _toastTimer?.cancel();
    _unsubscribe?.call();
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    if (_searchFocusNode.hasFocus && !_isSearchActive) {
      setState(() => _isSearchActive = true);
    }
  }

  void _activateSearch() {
    if (!_isSearchActive) {
      sounds.playTap();
      setState(() => _isSearchActive = true);
    }
    if (!_searchFocusNode.hasFocus) {
      _searchFocusNode.requestFocus();
    }
  }

  void _dismissSearch() {
    _searchFocusNode.unfocus();
    setState(() {
      _isSearchActive = false;
      _selectedSearchFilter = null;
      _searchController.clear();
    });
  }

  void _handleSearchClearOrClose() {
    sounds.playTap();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
      setState(() {});
      return;
    }
    if (_selectedSearchFilter != null) {
      setState(() => _selectedSearchFilter = null);
      if (!_searchFocusNode.hasFocus) {
        _searchFocusNode.requestFocus();
      }
      return;
    }
    _dismissSearch();
  }

  void _selectSearchFilter(AdminSearchFilter filter) {
    sounds.playTap();
    setState(() {
      _isSearchActive = true;
      _selectedSearchFilter = filter;
    });
  }

  bool _toggleContactPin(String contactId) {
    return backendService.togglePinContact(contactId);
  }

  void _reload() {
    if (!mounted) return;
    final syncedContacts =
        backendService.getContacts().where((c) => !c.isBlocked).toList();
    setState(() {
      _contacts = syncedContacts;
      _groups = backendService.getGroups();
      _reports = backendService.getAssignedReports();
      _reminders = backendService.getReminders();
      _allMessages = backendService.getAllMessagesForAdminSearch();
    });
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = text);
    _toastTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final customerCount = _contacts.where((c) => c.isCustomer == true).length;
    final totalUnreadCount =
        _contacts.fold<int>(0, (sum, c) => sum + c.unreadCount) +
            _groups.fold<int>(0, (sum, g) => sum + g.unreadCount);

    final filteredContacts = _contacts.where((c) {
      if (_activeTab == _ChatListTab.groups) return false;
      if (_showUnreadOnly && c.unreadCount <= 0) {
        return false;
      }
      if (_activeTab == _ChatListTab.customers && c.isCustomer != true) {
        return false;
      }
      if (query.isEmpty) return true;
      return c.savedName.toLowerCase().contains(query) ||
          c.actualName.toLowerCase().contains(query) ||
          c.phone.toLowerCase().contains(query);
    }).toList();

    final pinnedContacts = filteredContacts
        .where((c) => c.isPinned == true)
        .toList()
      ..sort((a, b) => (b.pinnedAt ?? 0).compareTo(a.pinnedAt ?? 0));

    final unpinnedContacts = filteredContacts
        .where((c) => c.isPinned != true)
        .toList()
      ..sort((a, b) => (b.lastActivityAt ?? 0).compareTo(a.lastActivityAt ?? 0));

    final showGroupsInList =
        _activeTab == _ChatListTab.groups ||
        (_showUnreadOnly && _activeTab == _ChatListTab.all);
    final filteredGroups = !showGroupsInList
        ? const <ChatGroup>[]
        : _groups.where((g) {
            if (_showUnreadOnly && g.unreadCount <= 0) {
              return false;
            }
            if (query.isEmpty) return true;
            return g.name.toLowerCase().contains(query) ||
                g.description.toLowerCase().contains(query);
          }).toList();

    final isEmptyResults = filteredContacts.isEmpty && filteredGroups.isEmpty;

    final showSearchSuffix = _isSearchActive ||
        _searchController.text.isNotEmpty ||
        _selectedSearchFilter != null;
    final activeFilterMeta = _selectedSearchFilter != null
        ? kAdminSearchFilterOptions.firstWhere(
            (o) => o.filter == _selectedSearchFilter,
          )
        : null;

    return Container(
      color: AppColors.bgDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Frosted Glass Sticky Top Header
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    decoration: const BoxDecoration(
                      color: Color.fromRGBO(30, 23, 22, 0.85),
                      border: Border(
                        bottom: BorderSide(
                          color: Color.fromRGBO(255, 255, 255, 0.1),
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'SmartFit',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: AppColors.textBright,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PopupMenuButton<String>(
                                  tooltip: 'Quick Add',
                                  color: const Color.fromRGBO(56, 42, 40, 0.98),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(
                                      color: Color.fromRGBO(255, 255, 255, 0.1),
                                    ),
                                  ),
                                  onOpened: () => sounds.playTap(),
                                  onSelected: (value) {
                                    if (value == 'add_contact') {
                                      sounds.playTap();
                                      setState(
                                        () => _showAddContactModal = true,
                                      );
                                    } else if (value == 'favorite_user') {
                                      sounds.playTap();
                                      setState(
                                        () => _showFavoriteUsersModal = true,
                                      );
                                    } else if (value == 'make_group') {
                                      sounds.playTap();
                                      widget.onOpenMakeGroup();
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem<String>(
                                      value: 'add_contact',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.person_add_alt_1_outlined,
                                        title: 'Add New Contact',
                                        subtitle: 'Save contact & tag as Customer',
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'favorite_user',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.star_outline_rounded,
                                        title: 'Add Favorite User',
                                        subtitle:
                                            'Pin priority clients to top of chats',
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'make_group',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.groups_outlined,
                                        title: 'Create New Group',
                                        subtitle: 'Add a wellness coaching group',
                                      ),
                                    ),
                                  ],
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: const Color.fromRGBO(
                                        42,
                                        32,
                                        31,
                                        0.8,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.1,
                                        ),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.add_rounded,
                                      size: 20,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PopupMenuButton<String>(
                                  tooltip: 'Application Menu',
                                  color: const Color.fromRGBO(56, 42, 40, 0.98),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(
                                      color: Color.fromRGBO(255, 255, 255, 0.1),
                                    ),
                                  ),
                                  onOpened: () => sounds.playTap(),
                                  onSelected: (value) {
                                    if (value == 'add_contact') {
                                      sounds.playTap();
                                      setState(
                                        () => _showAddContactModal = true,
                                      );
                                    } else if (value == 'read_all') {
                                      sounds.playChime();
                                      backendService.markAllAsRead();
                                    } else if (value == 'make_group') {
                                      sounds.playTap();
                                      widget.onOpenMakeGroup();
                                    } else if (value == 'star_messages') {
                                      sounds.playTap();
                                      widget.onOpenStarMessages();
                                    } else if (value == 'settings') {
                                      sounds.playTap();
                                      widget.onOpenSettings();
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem<String>(
                                      value: 'add_contact',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.person_add_alt_1_outlined,
                                        title: 'Add New Contact',
                                        subtitle: 'Tag & save as Customer',
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'read_all',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.done_all_rounded,
                                        title: 'Read All',
                                        subtitle:
                                            'Mark all chats & badges as read',
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'make_group',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.groups_outlined,
                                        title: 'Make Group',
                                        subtitle: '6, 7 to 20+ members',
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'star_messages',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.star_rounded,
                                        title: 'Global Star Messages',
                                        subtitle: 'All saved tips & chats',
                                      ),
                                    ),
                                    PopupMenuDivider(height: 1),
                                    PopupMenuItem<String>(
                                      value: 'settings',
                                      child: ChatListAdminMenuRow(
                                        icon: Icons.settings_outlined,
                                        title: 'Settings Menu',
                                        subtitle: 'Reminders, Block, Profile',
                                      ),
                                    ),
                                  ],
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: const Color.fromRGBO(
                                        42,
                                        32,
                                        31,
                                        0.8,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          255,
                                          255,
                                          255,
                                          0.1,
                                        ),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.more_vert_rounded,
                                      size: 18,
                                      color: Color(0xFFD8C4BC),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Pill Search Bar (triggers filter overlay menu on tap/focus)
                        TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onTap: _activateSearch,
                          onChanged: (_) => setState(() {
                            if (!_isSearchActive) {
                              _isSearchActive = true;
                            }
                          }),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color.fromRGBO(33, 27, 26, 0.95),
                            hintText: activeFilterMeta != null
                                ? 'Search within ${activeFilterMeta.label}...'
                                : 'Search',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: Color.fromRGBO(184, 163, 155, 0.72),
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                            suffixIcon: showSearchSuffix
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: _handleSearchClearOrClose,
                                    icon: const Icon(
                                      Icons.cancel_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary,
                                    ),
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: const BorderSide(
                                color: Color.fromRGBO(255, 255, 255, 0.1),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: BorderSide(
                                color: _isSearchActive
                                    ? AppColors.accentPrimary
                                    : const Color.fromRGBO(255, 255, 255, 0.1),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(999),
                              borderSide: const BorderSide(
                                color: AppColors.accentPrimary,
                              ),
                            ),
                          ),
                        ),

                        if (!_isSearchActive) ...[
                          const SizedBox(height: 10),

                          // Segmented Pill Filter Chips (All Chats, Groups, Customers)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(24, 18, 17, 0.9),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color.fromRGBO(255, 255, 255, 0.1),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: ChatListFilterChipButton(
                                    label: 'All Chats',
                                    active: _activeTab == _ChatListTab.all,
                                    onTap: () {
                                      sounds.playTap();
                                      setState(
                                        () => _activeTab = _ChatListTab.all,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: ChatListFilterChipButton(
                                    label: 'Groups',
                                    active: _activeTab == _ChatListTab.groups,
                                    onTap: () {
                                      sounds.playTap();
                                      setState(
                                        () => _activeTab = _ChatListTab.groups,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: ChatListFilterChipButton(
                                    label: 'Customers',
                                    countBadge: customerCount,
                                    active:
                                        _activeTab == _ChatListTab.customers,
                                    onTap: () {
                                      sounds.playTap();
                                      setState(
                                        () => _activeTab =
                                            _ChatListTab.customers,
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Dedicated Unread Messages Filter Button at top of chat list
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                sounds.playTap();
                                setState(
                                  () => _showUnreadOnly = !_showUnreadOnly,
                                );
                              },
                              borderRadius: BorderRadius.circular(999),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _showUnreadOnly
                                      ? AppColors.cardSurface
                                      : const Color.fromRGBO(33, 27, 26, 0.92),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _showUnreadOnly
                                        ? AppColors.accentPrimary
                                        : AppColors.borderWarm,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _showUnreadOnly
                                          ? Icons.mark_chat_unread_rounded
                                          : Icons.mark_chat_unread_outlined,
                                      size: 16,
                                      color: _showUnreadOnly
                                          ? AppColors.textBright
                                          : AppColors.accentLight,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Unread Messages',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: _showUnreadOnly
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: _showUnreadOnly
                                              ? AppColors.textBright
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (totalUnreadCount > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.accentPrimary,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '$totalUnreadCount',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textBright,
                                          ),
                                        ),
                                      )
                                    else
                                      const Text(
                                        '0',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontFamily: 'monospace',
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _showUnreadOnly ? 'Clear' : 'Filter',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _showUnreadOnly
                                            ? AppColors.accentLight
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Main Content Area (Search Dropdown/Results Overlay OR Chat List)
              Expanded(
                child: _isSearchActive
                    ? ChatListSearchPanel(
                        query: query,
                        activeFilterMeta: activeFilterMeta,
                        contacts: _contacts,
                        groups: _groups,
                        reports: _reports,
                        reminders: _reminders,
                        allMessages: _allMessages,
                        onDismissSearch: _dismissSearch,
                        onSelectFilter: _selectSearchFilter,
                        onClearFilterOnly: () {
                          sounds.playTap();
                          setState(() => _selectedSearchFilter = null);
                        },
                        onClearAllSearch: () {
                          sounds.playTap();
                          setState(() {
                            _selectedSearchFilter = null;
                            _searchController.clear();
                          });
                        },
                        onOpenChat: widget.onOpenChat,
                        onOpenPersonInfo: widget.onOpenPersonInfo,
                        onLongPressContact: (c) =>
                            setState(() => _selectedContactForMenu = c),
                        onPreviewAvatar: (data) =>
                            setState(() => _previewDpData = data),
                        onOpenPdf: widget.onOpenPdf,
                        onOpenImage: widget.onOpenImage,
                        onOpenReminders: widget.onOpenReminders,
                        onOpenSettings: widget.onOpenSettings,
                      )
                    : (_isLoading
                        ? const SingleChildScrollView(
                            child: ChatListSkeleton(count: 7),
                          )
                        : isEmptyResults
                            ? ChatListEmptyState(
                                query: query,
                                isGroups: _activeTab == _ChatListTab.groups,
                                isUnread: _showUnreadOnly,
                                isCustomers:
                                    _activeTab == _ChatListTab.customers,
                                onClearUnread: () {
                                  sounds.playTap();
                                  setState(() => _showUnreadOnly = false);
                                },
                                onOpenMakeGroup: widget.onOpenMakeGroup,
                                onOpenAddContact: () =>
                                    setState(() => _showAddContactModal = true),
                              )
                            : ListView(
                                padding: EdgeInsets.zero,
                                children: [
                                  if (_activeTab != _ChatListTab.groups)
                                    ...pinnedContacts.map(_buildContactRow),
                                  if (showGroupsInList)
                                    ...filteredGroups.map(_buildGroupRow),
                                  if (_activeTab != _ChatListTab.groups)
                                    ...unpinnedContacts.map(_buildContactRow),
                                ],
                              )),
              ),
            ],
          ),

          if (_selectedContactForMenu != null)
            ChatListContactContextMenu(
              contact: _selectedContactForMenu!,
              onClose: () => setState(() => _selectedContactForMenu = null),
              onTogglePin: () {
                sounds.playChime();
                final nowPinned = _toggleContactPin(_selectedContactForMenu!.id);
                _reload();
                setState(() => _selectedContactForMenu = null);
                _showToast(
                  nowPinned
                      ? 'Contact pinned to top of chats'
                      : 'Contact unpinned',
                );
              },
              onOpenPersonInfo: () {
                final contact = _selectedContactForMenu!;
                sounds.playTap();
                setState(() => _selectedContactForMenu = null);
                widget.onOpenPersonInfo(contact);
              },
              onOpenChat: () {
                final contactId = _selectedContactForMenu!.id;
                sounds.playTap();
                setState(() => _selectedContactForMenu = null);
                widget.onOpenChat(contactId);
              },
            ),

          if (_toastMessage != null)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(56, 42, 40, 0.95),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.accentPrimary),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.45),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.accentLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _toastMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          if (_showAddContactModal)
            AddContactModal(
              isOpen: _showAddContactModal,
              onClose: () => setState(() => _showAddContactModal = false),
              onContactAdded: (newContact) {
                _reload();
                widget.onOpenChat(newContact.id);
              },
            ),

          if (_showFavoriteUsersModal)
            FavoriteUsersModal(
              contacts: _contacts,
              onTogglePin: (contactId) {
                final contact = _contacts.firstWhere(
                  (c) => c.id == contactId,
                );
                final nowPinned = _toggleContactPin(contactId);
                _reload();
                _showToast(
                  nowPinned
                      ? '${contact.savedName} added to Favorites'
                      : '${contact.savedName} removed from Favorites',
                );
                return nowPinned;
              },
              onClose: () => setState(() => _showFavoriteUsersModal = false),
              onOpenAddContact: () {
                setState(() {
                  _showFavoriteUsersModal = false;
                  _showAddContactModal = true;
                });
              },
            ),

          if (_previewDpData != null)
            ProfilePictureModal(
              data: _previewDpData,
              onClose: () => setState(() => _previewDpData = null),
            ),
        ],
      ),
    );
  }

  Widget _buildContactRow(Contact contact) {
    return ChatListContactRow(
      contact: contact,
      onTap: () {
        sounds.playTap();
        widget.onOpenChat(contact.id);
      },
      onLongPress: () {
        sounds.playTap();
        setState(() => _selectedContactForMenu = contact);
      },
      onPreviewAvatar: (data) => setState(() => _previewDpData = data),
    );
  }

  Widget _buildGroupRow(ChatGroup group) {
    return ChatListGroupRow(
      group: group,
      onTap: () {
        sounds.playTap();
        widget.onOpenChat(group.id);
      },
    );
  }
}

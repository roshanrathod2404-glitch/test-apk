import 'dart:convert';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

/// Modal dialog for admins to create a multi-member wellness group,
/// matching src/components/MakeGroupModal.tsx.
class MakeGroupModal extends StatefulWidget {
  final VoidCallback onClose;
  final ValueChanged<String> onGroupCreated;

  const MakeGroupModal({
    super.key,
    required this.onClose,
    required this.onGroupCreated,
  });

  @override
  State<MakeGroupModal> createState() => _MakeGroupModalState();
}

class _MakeGroupModalState extends State<MakeGroupModal> {
  final _groupNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _searchController = TextEditingController();

  final Set<String> _selectedIds = {};
  String? _errorMessage;

  @override
  void dispose() {
    _groupNameController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelect(String id) {
    sounds.playTap();
    setState(() {
      _errorMessage = null;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _handleCreate() {
    final name = _groupNameController.text.trim();
    final desc = _descriptionController.text.trim();

    if (name.isEmpty) {
      sounds.playTap();
      setState(() => _errorMessage = 'Please enter a group name.');
      return;
    }
    if (_selectedIds.isEmpty) {
      sounds.playTap();
      setState(
        () => _errorMessage =
            'Please select at least 1 member to start the group.',
      );
      return;
    }

    try {
      sounds.playSend();
      final created = backendService.createGroup(
        name,
        desc.isNotEmpty
            ? desc
            : 'Wellness coaching and accountability group.',
        _selectedIds.toList(),
      );
      widget.onGroupCreated(created.id);
    } catch (err) {
      setState(() {
        final msg = err.toString().replaceFirst('Exception: ', '').trim();
        _errorMessage = msg.isNotEmpty ? msg : 'Unable to create group.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allContacts =
        backendService.getContacts().where((c) => !c.isBlocked).toList();
    final query = _searchController.text.trim().toLowerCase();
    final filteredContacts = allContacts.where((c) {
      if (query.isEmpty) return true;
      return c.savedName.toLowerCase().contains(query) ||
          c.actualName.toLowerCase().contains(query) ||
          c.phone.toLowerCase().contains(query);
    }).toList();

    final canCreate =
        _groupNameController.text.trim().isNotEmpty && _selectedIds.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () {
              sounds.playTap();
              widget.onClose();
            },
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                color: const Color.fromRGBO(0, 0, 0, 0.8),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 448,
                    maxHeight: MediaQuery.of(context).size.height * 0.92,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cardElevated),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.6),
                          blurRadius: 30,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Header
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFF2A201F),
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.cardElevated,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.groups_rounded,
                                  size: 20,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Create Wellness Group',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Select members from your contacts',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  sounds.playTap();
                                  widget.onClose();
                                },
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(
                                    color: AppColors.cardSurface,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Scrollable Body
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_errorMessage != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color:
                                          const Color.fromRGBO(69, 10, 10, 0.65),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color.fromRGBO(
                                          153,
                                          27,
                                          27,
                                          0.6,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          size: 16,
                                          color: Color(0xFFFECACA),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _errorMessage!,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFFFECACA),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],

                                const Text(
                                  'GROUP NAME & MISSION',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accentLight,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _groupNameController,
                                  maxLength: 120,
                                  onChanged: (_) =>
                                      setState(() => _errorMessage = null),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                  decoration: _groupInputDecoration(
                                    hintText: 'e.g. Morning Walkers Circle...',
                                    borderAlpha: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextField(
                                  controller: _descriptionController,
                                  maxLength: 500,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                  decoration: _groupInputDecoration(
                                    hintText:
                                        'Brief description / group wellness objective',
                                    borderAlpha: 0.4,
                                    verticalPadding: 9,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Member Counter
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'SELECT MEMBERS',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.accentLight,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.cardElevated,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '${_selectedIds.length + 1} Members',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Text(
                                      'Includes You',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Search box
                                TextField(
                                  controller: _searchController,
                                  maxLength: 80,
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                  decoration: _groupInputDecoration(
                                    hintText:
                                        'Search contacts by name or phone...',
                                    borderAlpha: 0.5,
                                    verticalPadding: 9,
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 16,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Contact Checkbox List
                                if (filteredContacts.isEmpty)
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: AppColors.bgDeep,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppColors.cardSurface,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Text(
                                      'No contacts available yet. Add a contact or wait for customers to sign in.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  )
                                else
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxHeight: 224),
                                    child: ListView.separated(
                                      shrinkWrap: true,
                                      itemCount: filteredContacts.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 6),
                                      itemBuilder: (context, idx) {
                                        final contact = filteredContacts[idx];
                                        final isSelected =
                                            _selectedIds.contains(contact.id);
                                        return _ContactCheckRow(
                                          contact: contact,
                                          isSelected: isSelected,
                                          onTap: () =>
                                              _toggleSelect(contact.id),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        // Footer Actions
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: Color(0xFF2A201F),
                            border: Border(
                              top: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () {
                                    sounds.playTap();
                                    widget.onClose();
                                  },
                                  style: TextButton.styleFrom(
                                    backgroundColor: AppColors.cardSurface,
                                    foregroundColor: AppColors.textPrimary,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Opacity(
                                  opacity: canCreate ? 1.0 : 0.4,
                                  child: ElevatedButton.icon(
                                    onPressed: canCreate ? _handleCreate : null,
                                    icon: const Icon(Icons.add_rounded, size: 16),
                                    label: Text(
                                      'Create Group (${_selectedIds.length + 1})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.accentPrimary,
                                      disabledBackgroundColor:
                                          AppColors.accentPrimary,
                                      foregroundColor: AppColors.textPrimary,
                                      disabledForegroundColor:
                                          AppColors.textPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _groupInputDecoration({
    required String hintText,
    required double borderAlpha,
    double verticalPadding = 11,
    Widget? prefixIcon,
  }) {
    final borderColor = Color.fromRGBO(96, 67, 61, borderAlpha);
    return InputDecoration(
      counterText: '',
      filled: true,
      fillColor: AppColors.cardSurface,
      hintText: hintText,
      hintStyle: const TextStyle(
        fontSize: 12,
        color: Color.fromRGBO(184, 163, 155, 0.5),
      ),
      prefixIcon: prefixIcon,
      contentPadding: EdgeInsets.symmetric(
        horizontal: prefixIcon != null ? 10 : 14,
        vertical: verticalPadding,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accentPrimary),
      ),
    );
  }
}

class _ContactCheckRow extends StatelessWidget {
  final Contact contact;
  final bool isSelected;
  final VoidCallback onTap;

  const _ContactCheckRow({
    required this.contact,
    required this.isSelected,
    required this.onTap,
  });

  Widget _buildAvatar() {
    final initialsSource =
        contact.actualName.isNotEmpty ? contact.actualName : contact.savedName;
    final initials = initialsSource.length >= 2
        ? initialsSource.substring(0, 2).toUpperCase()
        : (initialsSource.isNotEmpty ? initialsSource.toUpperCase() : '?');

    final safeAvatar = sanitizeMediaUrl(contact.avatar, MediaUrlContext.avatar);
    if (safeAvatar.startsWith('data:image/')) {
      final commaIdx = safeAvatar.indexOf(',');
      if (commaIdx > 0) {
        try {
          final bytes = base64Decode(safeAvatar.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: 32,
            height: 32,
            errorBuilder: (_, __, ___) => Text(initials),
          );
        } catch (_) {}
      }
    } else if (safeAvatar.startsWith('https://')) {
      return Image.network(
        safeAvatar,
        fit: BoxFit.cover,
        width: 32,
        height: 32,
        errorBuilder: (_, __, ___) => Text(initials),
      );
    }

    return Text(
      initials,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.cardSurface : AppColors.bgBase,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isSelected ? AppColors.accentPrimary : AppColors.cardSurface,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.cardElevated,
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: _buildAvatar(),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.savedName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    contact.phone.isNotEmpty ? contact.phone : contact.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.accentLight,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color:
                    isSelected ? AppColors.accentPrimary : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: isSelected
                    ? null
                    : Border.all(color: AppColors.cardElevated),
              ),
              alignment: Alignment.center,
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: AppColors.textPrimary,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

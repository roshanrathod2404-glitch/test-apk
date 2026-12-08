import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

class _DurationOption {
  final String label;
  final int durationSeconds;
  final String? badge;
  final String description;

  const _DurationOption({
    required this.label,
    required this.durationSeconds,
    this.badge,
    required this.description,
  });
}

const List<_DurationOption> _kDurationOptions = [
  _DurationOption(
    label: '24 hours',
    durationSeconds: 86400,
    badge: 'Popular',
    description: 'Messages disappear 1 day after being sent',
  ),
  _DurationOption(
    label: '7 days',
    durationSeconds: 604800,
    description: 'Messages disappear after 1 full week',
  ),
  _DurationOption(
    label: '90 days',
    durationSeconds: 7776000,
    description: 'Quarterly privacy cycle for health logs',
  ),
];

/// Per-chat disappearing timer configuration modal syncing directly to
/// Firestore via backendService, matching src/components/DisappearingMessagesModal.tsx.
class DisappearingMessagesModal extends StatefulWidget {
  final Contact contact;
  final VoidCallback onClose;
  final VoidCallback? onUpdated;

  const DisappearingMessagesModal({
    super.key,
    required this.contact,
    required this.onClose,
    this.onUpdated,
  });

  @override
  State<DisappearingMessagesModal> createState() =>
      _DisappearingMessagesModalState();
}

class _DisappearingMessagesModalState extends State<DisappearingMessagesModal> {
  late bool _isEnabled;
  late int _selectedDuration;

  @override
  void initState() {
    super.initState();
    final currentConfig = widget.contact.disappearingConfig;
    _isEnabled = currentConfig?.enabled ?? false;
    _selectedDuration = currentConfig?.durationSeconds ?? 86400;
  }

  _DurationOption get _activeOption => _kDurationOptions.firstWhere(
        (opt) => opt.durationSeconds == _selectedDuration,
        orElse: () => _kDurationOptions.first,
      );

  void _handleToggle() {
    sounds.playTap();
    setState(() => _isEnabled = !_isEnabled);
  }

  void _handleSelectDuration(int seconds) {
    sounds.playTap();
    setState(() => _selectedDuration = seconds);
  }

  void _handleSave() {
    sounds.playSend();
    backendService.setContactDisappearingMessages(
      widget.contact.id,
      _isEnabled,
      _selectedDuration,
      _activeOption.label,
    );
    widget.onUpdated?.call();
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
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
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: Container(color: const Color.fromRGBO(0, 0, 0, 0.70)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 448,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.90,
                ),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.bgBase,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.cardElevated),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.65),
                        blurRadius: 32,
                        offset: Offset(0, 16),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header
                        Container(
                          padding: const EdgeInsets.only(bottom: 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: AppColors.cardSurface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.cardElevated,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.timer_outlined,
                                        size: 20,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Disappearing Messages',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            'For ${widget.contact.savedName}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ],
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
                                    color: Color.fromRGBO(56, 42, 40, 0.60),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // ON / OFF Toggle Card
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color.fromRGBO(96, 67, 61, 0.60),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: _isEnabled
                                      ? AppColors.accentPrimary
                                      : const Color(0xFF2A201F),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.access_time_rounded,
                                  size: 16,
                                  color: _isEnabled
                                      ? Colors.white
                                      : AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isEnabled
                                          ? 'Timer Enabled'
                                          : 'Timer Disabled',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      _isEnabled
                                          ? 'Active duration: ${_activeOption.label}'
                                          : 'Messages remain in chat history',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: _handleToggle,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 48,
                                  height: 26,
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: _isEnabled
                                        ? AppColors.accentPrimary
                                        : AppColors.bgBase,
                                    border: _isEnabled
                                        ? null
                                        : Border.all(
                                            color: AppColors.cardElevated,
                                          ),
                                  ),
                                  alignment: _isEnabled
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: AppColors.textPrimary,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color.fromRGBO(0, 0, 0, 0.30),
                                          blurRadius: 4,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Duration Options vs Disabled Box
                        if (_isEnabled) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'SELECT AUTO-DELETE TIMEFRAME',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.6,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.verified_user_outlined,
                                      size: 12,
                                      color: AppColors.accentPrimary,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Encrypted Expiry',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontFamily: 'monospace',
                                        color: AppColors.accentPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final opt in _kDurationOptions) ...[
                            InkWell(
                              onTap: () =>
                                  _handleSelectDuration(opt.durationSeconds),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _selectedDuration == opt.durationSeconds
                                      ? AppColors.cardSurface
                                      : const Color(0xFF2A201F),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color:
                                        _selectedDuration == opt.durationSeconds
                                            ? AppColors.accentPrimary
                                            : AppColors.cardSurface,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _selectedDuration ==
                                                opt.durationSeconds
                                            ? AppColors.accentPrimary
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: _selectedDuration ==
                                                  opt.durationSeconds
                                              ? AppColors.accentPrimary
                                              : AppColors.cardElevated,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: _selectedDuration ==
                                              opt.durationSeconds
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 12,
                                              color: AppColors.bgBase,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                opt.label,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: _selectedDuration ==
                                                          opt.durationSeconds
                                                      ? AppColors.textPrimary
                                                      : AppColors.accentLight,
                                                ),
                                              ),
                                              if (opt.badge != null) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color.fromRGBO(
                                                      96,
                                                      67,
                                                      61,
                                                      0.60,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      999,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    opt.badge!.toUpperCase(),
                                                    style: const TextStyle(
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      letterSpacing: 0.5,
                                                      color:
                                                          AppColors.accentLight,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            opt.description,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFFA68F86),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          const Padding(
                            padding: EdgeInsets.fromLTRB(4, 2, 4, 0),
                            child: Text(
                              'When enabled, any new messages sent or received in this specific chat will automatically disappear for both sides after this timeframe. Existing messages remain unaffected.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFFA68F86),
                                height: 1.5,
                              ),
                            ),
                          ),
                        ] else ...[
                          Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2A201F),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.cardSurface),
                            ),
                            child: const Text(
                              'Disappearing messages are currently turned off for this contact. All chat history is retained normally.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.accentLight,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],

                        // Bottom Action Buttons
                        Container(
                          margin: const EdgeInsets.only(top: 20),
                          padding: const EdgeInsets.only(top: 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: AppColors.cardSurface),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    sounds.playTap();
                                    widget.onClose();
                                  },
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2A201F),
                                    foregroundColor: AppColors.accentLight,
                                    side: const BorderSide(
                                      color:
                                          Color.fromRGBO(96, 67, 61, 0.40),
                                    ),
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
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _handleSave,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentPrimary,
                                    foregroundColor: Colors.white,
                                    elevation: 1,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Save & Apply',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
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
}

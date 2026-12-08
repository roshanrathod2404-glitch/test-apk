import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

/// Custom time-bound AM/PM wellness reminders manager matching src/components/RemindersScreen.tsx.
class RemindersScreen extends StatefulWidget {
  final VoidCallback onBack;

  const RemindersScreen({
    super.key,
    required this.onBack,
  });

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  List<WellnessReminder> _reminders = [];
  bool _showAddModal = false;

  // New Reminder Form State
  ReminderCategory _category = ReminderCategory.water;
  String _hour = '08';
  String _minute = '00';
  ReminderPeriod _period = ReminderPeriod.am;
  List<String> _repeatDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
  String? _errorMsg;

  VoidCallback? _unsubscribe;

  static const List<String> _daysOfWeek = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static final List<String> _hours12 =
      List.generate(12, (i) => (i + 1).toString().padLeft(2, '0'));

  static const List<String> _minuteOptions = ['00', '15', '30', '45'];

  @override
  void initState() {
    super.initState();
    _reload();
    _unsubscribe = backendService.subscribe(_reload);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _reminders = backendService.getReminders();
    });
  }

  void _handleToggle(String id) {
    sounds.playTap();
    backendService.toggleReminder(id);
  }

  void _handleDelete(String id) {
    sounds.playTap();
    backendService.deleteReminder(id);
  }

  void _handleSaveReminder() {
    final trimmedTitle = _titleCtrl.text.trim();
    if (trimmedTitle.isEmpty) {
      sounds.playTap();
      setState(() => _errorMsg = 'Please enter a reminder title.');
      return;
    }

    try {
      sounds.playChime();
      backendService.addReminder(
        title: trimmedTitle,
        category: _category,
        time: '$_hour:$_minute',
        period: _period,
        repeatDays: _repeatDays.isNotEmpty ? _repeatDays : ['Daily'],
        isEnabled: true,
        notes: _notesCtrl.text.trim(),
      );

      _titleCtrl.clear();
      _notesCtrl.clear();
      setState(() {
        _errorMsg = null;
        _showAddModal = false;
      });
    } catch (e) {
      setState(() {
        _errorMsg = e.toString().isNotEmpty
            ? e.toString()
            : 'Unable to save reminder.';
      });
    }
  }

  void _toggleDay(String day) {
    sounds.playTap();
    setState(() {
      if (_repeatDays.contains(day)) {
        _repeatDays = _repeatDays.where((d) => d != day).toList();
      } else {
        _repeatDays = [..._repeatDays, day];
      }
    });
  }

  IconData _getCategoryIcon(ReminderCategory cat) {
    switch (cat) {
      case ReminderCategory.water:
        return Icons.water_drop_outlined;
      case ReminderCategory.stretch:
        return Icons.directions_run_rounded;
      case ReminderCategory.sleep:
        return Icons.nights_stay_outlined;
      case ReminderCategory.nutrition:
        return Icons.restaurant_outlined;
      case ReminderCategory.mindfulness:
        return Icons.self_improvement_rounded;
      case ReminderCategory.workout:
        return Icons.fitness_center_rounded;
    }
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Sticky Header
              Container(
                decoration: const BoxDecoration(
                  color: Color.fromRGBO(33, 27, 26, 0.95),
                  border: Border(
                    bottom: BorderSide(color: AppColors.cardSurface),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () {
                            sounds.playTap();
                            widget.onBack();
                          },
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: AppColors.textPrimary,
                          ),
                          tooltip: 'Back',
                        ),
                        const Text(
                          'Wellness Reminders',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            sounds.playTap();
                            setState(() {
                              _errorMsg = null;
                              _showAddModal = true;
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardElevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: AppColors.textPrimary,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Add',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Body
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    // Description Banner
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color.fromRGBO(96, 67, 61, 0.60),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.cardElevated,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.access_time_rounded,
                                size: 20,
                                color: AppColors.accentLight,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Custom AM/PM Schedules',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Stay aligned with hydration, mobility, and breathwork cadence throughout your day.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.45,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Reminders List
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _reminders.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                color:
                                    const Color.fromRGBO(42, 32, 31, 0.70),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: AppColors.cardSurface,
                                ),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    size: 32,
                                    color: Color.fromRGBO(193, 160, 148, 0.60),
                                  ),
                                  SizedBox(height: 10),
                                  Text(
                                    'No Reminders Yet',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Tap "Add" above to create your first scheduled coaching reminder.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: _reminders.map((rem) {
                                final subtitle = (rem.notes != null &&
                                        rem.notes!.isNotEmpty)
                                    ? rem.notes!
                                    : rem.repeatDays.join(', ');
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Opacity(
                                    opacity: rem.isEnabled ? 1.0 : 0.60,
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: rem.isEnabled
                                            ? AppColors.cardSurface
                                            : const Color.fromRGBO(
                                                42,
                                                32,
                                                31,
                                                0.60,
                                              ),
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: rem.isEnabled
                                              ? AppColors.cardElevated
                                              : AppColors.cardSurface,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  color: const Color.fromRGBO(
                                                    96,
                                                    67,
                                                    61,
                                                    0.60,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                                alignment: Alignment.center,
                                                child: Icon(
                                                  _getCategoryIcon(
                                                    rem.category,
                                                  ),
                                                  size: 18,
                                                  color: AppColors.accentLight,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Text(
                                                          rem.time,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 18,
                                                            fontFamily:
                                                                'monospace',
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AppColors
                                                                .textPrimary,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 8,
                                                            vertical: 2,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AppColors
                                                                .cardElevated,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              6,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            rem.period.value,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 10,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AppColors
                                                                  .accentLight,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      rem.title,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              _ReminderToggleSwitch(
                                                value: rem.isEnabled,
                                                onChanged: (_) =>
                                                    _handleToggle(rem.id),
                                              ),
                                            ],
                                          ),
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 12),
                                            padding:
                                                const EdgeInsets.only(top: 10),
                                            decoration: const BoxDecoration(
                                              border: Border(
                                                top: BorderSide(
                                                  color: Color.fromRGBO(
                                                    96,
                                                    67,
                                                    61,
                                                    0.30,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    subtitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color:
                                                          AppColors.textMuted,
                                                    ),
                                                  ),
                                                ),
                                                InkWell(
                                                  onTap: () =>
                                                      _handleDelete(rem.id),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: const Padding(
                                                    padding: EdgeInsets.all(4),
                                                    child: Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      size: 16,
                                                      color: Color(0xFFFCA5A5),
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
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (_showAddModal) _buildAddReminderModal(),
        ],
      ),
    );
  }

  Widget _buildAddReminderModal() {
    final maxHeight = MediaQuery.of(context).size.height * 0.92;
    return Material(
      color: const Color.fromRGBO(0, 0, 0, 0.80),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 448, maxHeight: maxHeight),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.bgBase,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.cardElevated),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.65),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Modal Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFF2A201F),
                      border: Border(
                        bottom: BorderSide(color: AppColors.cardSurface),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 18,
                              color: AppColors.accentLight,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'New Time-Bound Reminder',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => setState(() => _showAddModal = false),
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

                  // Modal Body
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_errorMsg != null) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color.fromRGBO(69, 10, 10, 0.60),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color.fromRGBO(153, 27, 27, 0.60),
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
                                      _errorMsg!,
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

                          // Title
                          const Text(
                            'REMINDER TITLE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _titleCtrl,
                            maxLength: 140,
                            onChanged: (_) {
                              if (_errorMsg != null) {
                                setState(() => _errorMsg = null);
                              }
                            },
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary,
                            ),
                            decoration: _modalInputDecoration(
                              'e.g. Afternoon Water Glass, Breathwork...',
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Time Picker (Hour, Minute, AM/PM)
                          const Text(
                            'TIME (12-HOUR AM / PM)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        96,
                                        67,
                                        61,
                                        0.60,
                                      ),
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _hour,
                                      isExpanded: true,
                                      dropdownColor: AppColors.bgBase,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                        color: AppColors.textPrimary,
                                      ),
                                      items: _hours12
                                          .map(
                                            (h) => DropdownMenuItem(
                                              value: h,
                                              child: Text(h),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _hour = v);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        96,
                                        67,
                                        61,
                                        0.60,
                                      ),
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _minute,
                                      isExpanded: true,
                                      dropdownColor: AppColors.bgBase,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                        color: AppColors.textPrimary,
                                      ),
                                      items: _minuteOptions
                                          .map(
                                            (m) => DropdownMenuItem(
                                              value: m,
                                              child: Text('$m min'),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _minute = v);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  height: 46,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color.fromRGBO(
                                        96,
                                        67,
                                        61,
                                        0.60,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: ReminderPeriod.values.map((p) {
                                      final active = _period == p;
                                      return Expanded(
                                        child: InkWell(
                                          onTap: () =>
                                              setState(() => _period = p),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Container(
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? AppColors.accentPrimary
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              p.value,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: active
                                                    ? AppColors.textPrimary
                                                    : AppColors.textMuted,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Category
                          const Text(
                            'CATEGORY',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: ReminderCategory.values.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              mainAxisExtent: 38,
                            ),
                            itemBuilder: (context, idx) {
                              final cat = ReminderCategory.values[idx];
                              final selected = _category == cat;
                              return InkWell(
                                onTap: () => setState(() => _category = cat),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.cardElevated
                                        : AppColors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.accentPrimary
                                          : const Color.fromRGBO(
                                              96,
                                              67,
                                              61,
                                              0.40,
                                            ),
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _getCategoryIcon(cat),
                                        size: 14,
                                        color: AppColors.accentLight,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          _capitalize(cat.value),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: selected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: selected
                                                ? AppColors.textPrimary
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Repeat Days
                          const Text(
                            'REPEAT SCHEDULE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: _daysOfWeek.map((day) {
                              final selected = _repeatDays.contains(day);
                              return InkWell(
                                onTap: () => _toggleDay(day),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.accentPrimary
                                        : AppColors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: selected
                                        ? null
                                        : Border.all(
                                            color: const Color.fromRGBO(
                                              96,
                                              67,
                                              61,
                                              0.30,
                                            ),
                                          ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    day[0],
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? AppColors.textPrimary
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),

                          // Notes
                          const Text(
                            'ROUTINE INSTRUCTIONS / NOTES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _notesCtrl,
                            maxLength: 400,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary,
                            ),
                            decoration: _modalInputDecoration(
                              'e.g. Add pinch of mineral salts, 4-7-8 breathing',
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Sound Preview
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color.fromRGBO(56, 42, 40, 0.50),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color.fromRGBO(96, 67, 61, 0.30),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.volume_up_outlined,
                                      size: 16,
                                      color: AppColors.accentLight,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Calming Chime Sound',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () => sounds.playChime(),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardElevated,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Test Chime',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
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

                  // Modal Footer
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
                          child: OutlinedButton(
                            onPressed: () =>
                                setState(() => _showAddModal = false),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.cardSurface,
                              foregroundColor: AppColors.textPrimary,
                              side: BorderSide.none,
                              minimumSize: const Size.fromHeight(42),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _handleSaveReminder,
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text(
                              'Save Reminder',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentPrimary,
                              foregroundColor: AppColors.textPrimary,
                              minimumSize: const Size.fromHeight(42),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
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
    );
  }

  InputDecoration _modalInputDecoration(String hint) {
    return InputDecoration(
      counterText: '',
      filled: true,
      fillColor: AppColors.cardSurface,
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 12,
        color: Color.fromRGBO(184, 163, 155, 0.50),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            const BorderSide(color: Color.fromRGBO(96, 67, 61, 0.60)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            const BorderSide(color: Color.fromRGBO(96, 67, 61, 0.60)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accentPrimary),
      ),
    );
  }
}

class _ReminderToggleSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ReminderToggleSwitch({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 48,
        height: 24,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? AppColors.accentPrimary : AppColors.bgBase,
          borderRadius: BorderRadius.circular(999),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: AppColors.textPrimary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.35),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

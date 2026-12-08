import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../services/backend_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

/// Modal dialog for admins to manually save a new contact and classify customer status,
/// matching src/components/AddContactModal.tsx.
class AddContactModal extends StatefulWidget {
  final bool isOpen;
  final VoidCallback onClose;
  final ValueChanged<Contact> onContactAdded;

  const AddContactModal({
    super.key,
    required this.isOpen,
    required this.onClose,
    required this.onContactAdded,
  });

  @override
  State<AddContactModal> createState() => _AddContactModalState();
}

class _AddContactModalState extends State<AddContactModal> {
  final _savedNameController = TextEditingController();
  final _actualNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isCustomer = true;
  String _errorMessage = '';

  @override
  void didUpdateWidget(covariant AddContactModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) {
      _savedNameController.clear();
      _actualNameController.clear();
      _phoneController.clear();
      _emailController.clear();
      _isCustomer = true;
      _errorMessage = '';
    }
  }

  @override
  void dispose() {
    _savedNameController.dispose();
    _actualNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final savedName = _savedNameController.text.trim();
    final actualName = _actualNameController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();

    if (savedName.isEmpty) {
      sounds.playTap();
      setState(() => _errorMessage = 'Please enter a contact name.');
      return;
    }
    if (phone.isEmpty) {
      sounds.playTap();
      setState(() => _errorMessage = 'Please enter a phone number.');
      return;
    }

    try {
      sounds.playChime();
      final created = backendService.addContact(
        savedName: savedName,
        actualName: actualName.isNotEmpty ? actualName : savedName,
        phone: phone,
        email: email,
        isCustomer: _isCustomer,
      );
      widget.onContactAdded(created);
      widget.onClose();
    } catch (err) {
      setState(() {
        _errorMessage = err.toString().replaceFirst('Exception: ', '').trim();
        if (_errorMessage.isEmpty) {
          _errorMessage = 'Unable to add contact.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOpen) return const SizedBox.shrink();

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
              child: Container(
                color: const Color.fromRGBO(0, 0, 0, 0.75),
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 384),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgBase,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cardElevated),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.55),
                          blurRadius: 28,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: AppColors.cardSurface,
                            border: Border(
                              bottom: BorderSide(color: AppColors.cardElevated),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: AppColors.cardElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 16,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Add New Contact',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Save contact & customer status',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  sounds.playTap();
                                  widget.onClose();
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.accentLight,
                                ),
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Form Body
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_errorMessage.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color.fromRGBO(69, 10, 10, 0.65),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color.fromRGBO(153, 27, 27, 0.6),
                                    ),
                                  ),
                                  child: Text(
                                    _errorMessage,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFFECACA),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],
                              _FieldLabel(
                                icon: Icons.person_outline_rounded,
                                label: 'SAVED NAME *',
                              ),
                              const SizedBox(height: 4),
                              _DarkTextField(
                                controller: _savedNameController,
                                hintText: 'e.g. Priya Sharma',
                                maxLength: 120,
                                autofocus: true,
                                onChanged: (_) {
                                  if (_errorMessage.isNotEmpty) {
                                    setState(() => _errorMessage = '');
                                  }
                                },
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel(
                                icon: Icons.person_outline_rounded,
                                label: 'PROFILE / ACTUAL NAME (OPTIONAL)',
                              ),
                              const SizedBox(height: 4),
                              _DarkTextField(
                                controller: _actualNameController,
                                hintText: 'e.g. Dr. Priya Sharma, M.D.',
                                maxLength: 120,
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel(
                                icon: Icons.phone_outlined,
                                label: 'PHONE NUMBER *',
                              ),
                              const SizedBox(height: 4),
                              _DarkTextField(
                                controller: _phoneController,
                                hintText: 'e.g. +1 (555) 234-8901',
                                maxLength: 40,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) {
                                  if (_errorMessage.isNotEmpty) {
                                    setState(() => _errorMessage = '');
                                  }
                                },
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel(
                                icon: Icons.mail_outline_rounded,
                                label: 'EMAIL ADDRESS (OPTIONAL)',
                              ),
                              const SizedBox(height: 4),
                              _DarkTextField(
                                controller: _emailController,
                                hintText: 'name@example.com',
                                maxLength: 160,
                                keyboardType: TextInputType.emailAddress,
                              ),
                              const SizedBox(height: 14),

                              // Customer Toggle Card
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.cardSurface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.cardElevated,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Do you want to add this contact as a Customer?',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            "Tagging as a Customer adds them directly to your 'Customers' filter tab.",
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: AppColors.accentLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    GestureDetector(
                                      onTap: () {
                                        sounds.playTap();
                                        setState(
                                          () => _isCustomer = !_isCustomer,
                                        );
                                      },
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        width: 48,
                                        height: 26,
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          color: _isCustomer
                                              ? AppColors.accentPrimary
                                              : AppColors.bgBase,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: _isCustomer
                                              ? null
                                              : Border.all(
                                                  color:
                                                      AppColors.cardElevated,
                                                ),
                                        ),
                                        alignment: _isCustomer
                                            ? Alignment.centerRight
                                            : Alignment.centerLeft,
                                        child: Container(
                                          width: 20,
                                          height: 20,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Color.fromRGBO(
                                                  0,
                                                  0,
                                                  0,
                                                  0.25,
                                                ),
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
                              const SizedBox(height: 14),

                              // Actions
                              Container(
                                padding: const EdgeInsets.only(top: 10),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: AppColors.cardSurface,
                                    ),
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
                                          backgroundColor:
                                              AppColors.cardSurface,
                                          foregroundColor:
                                              AppColors.accentLight,
                                          side: const BorderSide(
                                            color: Color.fromRGBO(
                                              96,
                                              67,
                                              61,
                                              0.5,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                      child: ElevatedButton.icon(
                                        onPressed: _handleSubmit,
                                        icon: const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Save Contact',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              AppColors.accentPrimary,
                                          foregroundColor: Colors.white,
                                          elevation: 2,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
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

class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FieldLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 12, color: AppColors.accentLight),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.accentLight,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

class _DarkTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final int maxLength;
  final bool autofocus;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  const _DarkTextField({
    required this.controller,
    required this.hintText,
    required this.maxLength,
    this.autofocus = false,
    this.keyboardType,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLength: maxLength,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: AppColors.cardSurface,
        hintText: hintText,
        hintStyle: const TextStyle(
          fontSize: 12,
          color: Color.fromRGBO(184, 163, 155, 0.7),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: Color.fromRGBO(96, 67, 61, 0.6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: Color.fromRGBO(96, 67, 61, 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accentPrimary),
        ),
      ),
    );
  }
}

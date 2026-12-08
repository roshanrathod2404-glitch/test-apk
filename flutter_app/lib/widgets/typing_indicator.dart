import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Animated 3-dot typing indicator matching the SmartFit dark espresso theme.
class TypingDots extends StatefulWidget {
  final Color? color;
  final double dotSize;
  final double spacing;

  const TypingDots({
    super.key,
    this.color,
    this.dotSize = 6,
    this.spacing = 4,
  });

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.color ?? AppColors.accentLight;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value - index * 0.18) % 1.0;
            final wave = math.sin(phase * math.pi * 2);
            final normalized = ((wave + 1.0) / 2.0).clamp(0.0, 1.0);
            final scale = 0.72 + (normalized * 0.36);
            final opacity = 0.40 + (normalized * 0.60);
            final offsetY = -2.2 * normalized;

            return Padding(
              padding: EdgeInsets.only(right: index < 2 ? widget.spacing : 0),
              child: Transform.translate(
                offset: Offset(0, offsetY),
                child: Transform.scale(
                  scale: scale,
                  child: Opacity(
                    opacity: opacity,
                    child: Container(
                      width: widget.dotSize,
                      height: widget.dotSize,
                      decoration: BoxDecoration(
                        color: baseColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Incoming chat bubble shown at the bottom of the message thread while the
/// trainer ("Sir") or customer is actively composing a message.
class TypingIndicatorBubble extends StatelessWidget {
  final String label;

  const TypingIndicatorBubble({
    super.key,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(16),
            ),
            border: Border.all(color: AppColors.borderWarm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TypingDots(
                color: AppColors.accentPrimary,
                dotSize: 6,
                spacing: 4,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Reusable animated skeleton loaders with gradient shimmer effect matching
/// src/components/SkeletonLoaders.tsx.
class ChatListSkeleton extends StatelessWidget {
  final int count;

  const ChatListSkeleton({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading conversations',
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: count,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          thickness: 1,
          color: Color.fromRGBO(255, 255, 255, 0.05),
        ),
        itemBuilder: (context, i) {
          final titleRatio = (40 + (i % 3) * 15) / 100.0;
          final subRatio = (60 + (i % 4) * 10) / 100.0;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                ShimmerSurface(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(38, 38, 38, 0.8),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color.fromRGBO(255, 255, 255, 0.05),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: titleRatio,
                              child: ShimmerSurface(
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  height: 14,
                                  color: const Color(0xFF262626),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ShimmerSurface(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 10,
                              width: 40,
                              color: const Color.fromRGBO(38, 38, 38, 0.6),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: subRatio,
                              child: ShimmerSurface(
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  height: 12,
                                  color: const Color.fromRGBO(38, 38, 38, 0.6),
                                ),
                              ),
                            ),
                          ),
                          if (i % 2 == 0) ...[
                            const SizedBox(width: 12),
                            ShimmerSurface(
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color.fromRGBO(142, 101, 89, 0.30),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class ChatMessageSkeleton extends StatelessWidget {
  const ChatMessageSkeleton({super.key});

  Widget _line(double widthFactor, Color color, {double height = 12}) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: ShimmerSurface(
        borderRadius: BorderRadius.circular(999),
        child: Container(height: height, color: color),
      ),
    );
  }

  Widget _timeStampLine(double width, Color color) {
    return Align(
      alignment: Alignment.centerRight,
      child: ShimmerSurface(
        borderRadius: BorderRadius.circular(4),
        child: Container(width: width, height: 8, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const incomingBg = Color.fromRGBO(38, 38, 38, 0.8);
    const outgoingBg = Color.fromRGBO(59, 41, 37, 0.9);
    const borderCol = Color.fromRGBO(255, 255, 255, 0.10);

    return Semantics(
      label: 'Loading messages',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Incoming message
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ShimmerSurface(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF262626),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color.fromRGBO(255, 255, 255, 0.05),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 208,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: incomingBg,
                    border: Border.all(color: borderCol),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                      bottomLeft: Radius.circular(3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(0.85, const Color.fromRGBO(64, 64, 64, 0.6)),
                      const SizedBox(height: 8),
                      _line(0.65, const Color.fromRGBO(64, 64, 64, 0.5)),
                      const SizedBox(height: 8),
                      _timeStampLine(40, const Color.fromRGBO(64, 64, 64, 0.4)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Outgoing message
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 256,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: outgoingBg,
                  border: Border.all(color: borderCol),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line(0.90, const Color(0xFF523A35)),
                    const SizedBox(height: 8),
                    _line(0.75, const Color.fromRGBO(82, 58, 53, 0.8)),
                    const SizedBox(height: 8),
                    _line(0.45, const Color.fromRGBO(82, 58, 53, 0.6)),
                    const SizedBox(height: 8),
                    _timeStampLine(48, const Color.fromRGBO(110, 79, 72, 0.5)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Incoming short message
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ShimmerSurface(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFF262626),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color.fromRGBO(255, 255, 255, 0.05),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 160,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: incomingBg,
                    border: Border.all(color: borderCol),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                      bottomLeft: Radius.circular(3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(0.80, const Color.fromRGBO(64, 64, 64, 0.6)),
                      const SizedBox(height: 8),
                      _timeStampLine(32, const Color.fromRGBO(64, 64, 64, 0.4)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Outgoing card skeleton
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 240,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: outgoingBg,
                  border: Border.all(color: borderCol),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerSurface(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 96,
                        width: double.infinity,
                        color: const Color.fromRGBO(82, 58, 53, 0.7),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _line(0.70, const Color(0xFF523A35)),
                    const SizedBox(height: 8),
                    _timeStampLine(40, const Color.fromRGBO(110, 79, 72, 0.5)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

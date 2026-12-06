import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/personal_record_model.dart';

Future<void> showPrCelebration(
    BuildContext context, List<PrAchievement> items) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PrDialog(items: items),
  );
}

class _PrDialog extends StatelessWidget {
  const _PrDialog({required this.items});
  final List<PrAchievement> items;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<PrAchievement>>{};
    for (final a in items) {
      grouped.putIfAbsent(a.variationName, () => []).add(a);
    }
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (context, v, child) =>
                  Transform.scale(scale: v, child: child),
              child: const Icon(Icons.emoji_events,
                  size: 72, color: AppColors.neon),
            ),
            const SizedBox(height: 8),
            const Text('New personal record!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            for (final entry in grouped.entries) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(entry.key,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              for (final a in entry.value)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(a.description,
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 13)),
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Nice!'),
        ),
      ],
    );
  }
}

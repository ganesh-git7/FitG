import 'package:fitg/services/pr_service.dart';
import 'package:fitg/services/progressive_overload_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 1, 1);
  final t1 = DateTime(2026, 1, 8);

  final existing = [
    PrRecord(variationId: 'v', type: PrType.maxWeight, value: 50, weightKg: 50, reps: 8, achievedAt: t0),
    PrRecord(variationId: 'v', type: PrType.bestRepsAtWeight, value: 8, weightKg: 50, reps: 8, achievedAt: t0),
    PrRecord(variationId: 'v', type: PrType.estimated1rm, value: 50 * (1 + 8 / 30), weightKg: 50, reps: 8, achievedAt: t0),
  ];

  test('first ever session creates baselines only', () {
    final r = PrService.detect(
      variationId: 'v',
      sets: const [SetEntry(50, 8)],
      existing: const [],
      achievedAt: t0,
    );
    expect(r, isNotEmpty);
    expect(r.every((p) => p.record.isBaseline), isTrue);
    expect(r.any((p) => p.isCelebration), isFalse);
  });

  test('no PR when nothing is beaten', () {
    final r = PrService.detect(
      variationId: 'v',
      sets: const [SetEntry(50, 8), SetEntry(45, 8)],
      existing: existing,
      achievedAt: t1,
    );
    // 45 kg is a new weight -> baseline only, not a celebrated PR.
    expect(r.where((p) => p.isCelebration), isEmpty);
  });

  test('more reps at same weight', () {
    final r = PrService.detect(
      variationId: 'v',
      sets: const [SetEntry(50, 10)],
      existing: existing,
      achievedAt: t1,
    );
    final reps =
        r.firstWhere((p) => p.record.type == PrType.bestRepsAtWeight);
    expect(reps.previousValue, 8);
    expect(reps.record.value, 10);
    expect(reps.improvementPercent, closeTo(25, 0.001));
    expect(reps.isCelebration, isTrue);
    expect(r.any((p) => p.record.type == PrType.maxWeight), isFalse);
    expect(r.any((p) => p.record.type == PrType.estimated1rm), isTrue);
  });

  test('heavier weight is a max-weight PR', () {
    final r = PrService.detect(
      variationId: 'v',
      sets: const [SetEntry(55, 5)],
      existing: existing,
      achievedAt: t1,
    );
    final mw = r.firstWhere((p) => p.record.type == PrType.maxWeight);
    expect(mw.record.value, 55);
    expect(mw.previousValue, 50);
    expect(mw.isCelebration, isTrue);
    expect(mw.improvementPercent, closeTo(10, 0.001));
  });

  test('detect never mutates existing history', () {
    final before = existing.length;
    PrService.detect(
      variationId: 'v',
      sets: const [SetEntry(60, 5)],
      existing: existing,
      achievedAt: t1,
    );
    expect(existing.length, before);
  });
}

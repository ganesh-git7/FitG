import 'package:fitg/models/personal_record_model.dart';
import 'package:fitg/models/exercise_model.dart';
import 'package:fitg/models/progress_model.dart';
import 'package:fitg/services/pr_service.dart';
import 'package:fitg/services/progress_service.dart';
import 'package:fitg/services/progressive_overload_service.dart';
import 'package:flutter_test/flutter_test.dart';

VariationSession vs(int day, List<SetEntry> sets) =>
    VariationSession(DateTime(2026, 1, day), sets);

StoredPr stored(PrType type, double value,
        {double? weight, double? prev, bool baseline = false, int day = 1, String id = 'v1', String name = 'Bench'}) =>
    StoredPr(
      id: '$type$value$day',
      variationId: id,
      variationName: name,
      exerciseName: name,
      muscle: MuscleGroup.chest,
      type: type,
      value: value,
      weightKg: weight,
      previousValue: prev,
      isBaseline: baseline,
      achievedAt: DateTime(2026, 1, day),
    );

void main() {
  group('ProgressService', () {
    test('no sessions', () {
      final s = ProgressService.analyze([]);
      expect(s.stats, isEmpty);
      expect(s.confirmedTrend, isFalse);
      expect(s.latest, isNull);
    });

    test('steady improvement over 3 sessions is a confirmed trend', () {
      final s = ProgressService.analyze([
        vs(1, const [SetEntry(50, 8)]),
        vs(8, const [SetEntry(50, 9)]),
        vs(15, const [SetEntry(50, 10)]),
      ]);
      expect(s.stats.map((x) => x.status), [
        OverloadStatus.firstSession,
        OverloadStatus.repsIncreased,
        OverloadStatus.repsIncreased,
      ]);
      expect(s.confirmedTrend, isTrue);
      expect(s.latest!.status, OverloadStatus.repsIncreased);
      expect(s.stats.last.e1rm, greaterThan(s.stats.first.e1rm));
    });

    test('one or two good sessions are not a trend', () {
      final s = ProgressService.analyze([
        vs(1, const [SetEntry(50, 8)]),
        vs(8, const [SetEntry(50, 10)]),
      ]);
      expect(s.latest!.isProgress, isTrue);
      expect(s.confirmedTrend, isFalse);
    });

    test('up and down is not a trend', () {
      final s = ProgressService.analyze([
        vs(1, const [SetEntry(50, 8)]),
        vs(8, const [SetEntry(50, 6)]),
        vs(15, const [SetEntry(50, 8)]),
      ]);
      expect(s.confirmedTrend, isFalse);
      expect(s.stats[1].status, OverloadStatus.reduced);
    });

    test('e1RM ignores very high-rep sets and volume is summed', () {
      final s = ProgressService.analyze([
        vs(1, const [SetEntry(100, 20), SetEntry(50, 5)]),
      ]);
      expect(s.stats.single.e1rm, closeTo(50 * (1 + 5 / 30), 1e-9));
      expect(s.stats.single.volume, 100 * 20 + 50 * 5);
      expect(s.stats.single.topWeight, 100);
    });
  });

  group('PR model helpers', () {
    test('db mapping round-trips', () {
      for (final t in PrType.values) {
        expect(prTypeFromDb(prTypeToDb(t)), t);
      }
    });

    test('describePr', () {
      expect(
        describePr(type: PrType.maxWeight, value: 55, previous: 50, percent: 10),
        'Max weight: 55 kg (was 50 kg, +10.0%)',
      );
      expect(
        describePr(
            type: PrType.bestRepsAtWeight,
            value: 10,
            weightKg: 50,
            previous: 8,
            percent: 25),
        'Best reps at 50 kg: 10 (was 8, +25.0%)',
      );
      expect(
        describePr(
            type: PrType.estimated1rm,
            value: 66.666,
            previous: 63.333,
            percent: 5.263),
        'Estimated 1RM: 66.7 kg (was 63.3 kg, +5.3%)',
      );
      expect(describePr(type: PrType.maxWeight, value: 50),
          'Max weight: 50 kg (first record)');
    });

    test('summarize keeps the best per type and per weight', () {
      final list = [
        stored(PrType.maxWeight, 50, day: 1),
        stored(PrType.maxWeight, 55, prev: 50, day: 8),
        stored(PrType.bestRepsAtWeight, 8, weight: 50, day: 1),
        stored(PrType.bestRepsAtWeight, 10, weight: 50, prev: 8, day: 8),
        stored(PrType.bestRepsAtWeight, 5, weight: 55, day: 8),
        stored(PrType.estimated1rm, 64, day: 8),
        stored(PrType.maxWeight, 30, id: 'v2', name: 'Curl', day: 2),
      ];
      final s = VariationPrSummary.summarize(list);
      expect(s.length, 2);
      final bench = s.firstWhere((x) => x.variationId == 'v1');
      expect(bench.maxWeight!.value, 55);
      expect(bench.e1rm!.value, 64);
      expect(bench.repsAtWeight.map((r) => r.weightKg), [55, 50]); // heaviest first
      expect(bench.repsAtWeight.last.value, 10);
    });

    test('improvement percent', () {
      expect(stored(PrType.maxWeight, 55, prev: 50).improvementPercent,
          closeTo(10, 1e-9));
      expect(stored(PrType.maxWeight, 50).improvementPercent, isNull);
    });
  });

  test('LastWorkoutOverload text', () {
    const a = LastWorkoutOverload(improved: 3, maintained: 1, reduced: 1);
    expect(a.headline, '3 of 5 exercises improved vs last time');
    expect(a.details, '1 maintained · 1 lower');
    const b = LastWorkoutOverload(baseline: 2);
    expect(b.headline, contains('baselines'));
  });
}

import '../core/utilities/format.dart';
import '../services/pr_service.dart';
import 'exercise_model.dart';

String prTypeToDb(PrType t) => switch (t) {
      PrType.maxWeight => 'max_weight',
      PrType.bestRepsAtWeight => 'best_reps_at_weight',
      PrType.estimated1rm => 'estimated_1rm',
    };

PrType prTypeFromDb(String s) =>
    PrType.values.firstWhere((t) => prTypeToDb(t) == s);

String prTypeLabel(PrType t) => switch (t) {
      PrType.maxWeight => 'Max weight',
      PrType.bestRepsAtWeight => 'Best reps at weight',
      PrType.estimated1rm => 'Estimated 1RM',
    };

/// e.g. "Best reps at 50 kg: 10 (was 8, +25.0%)".
String describePr({
  required PrType type,
  required double value,
  double? weightKg,
  double? previous,
  double? percent,
}) {
  final main = switch (type) {
    PrType.maxWeight => 'Max weight: ${fmt(value)} kg',
    PrType.bestRepsAtWeight =>
      'Best reps at ${fmt(weightKg ?? 0)} kg: ${value.round()}',
    PrType.estimated1rm => 'Estimated 1RM: ${value.toStringAsFixed(1)} kg',
  };
  if (previous == null) return '$main (first record)';
  final prevText = switch (type) {
    PrType.maxWeight => '${fmt(previous)} kg',
    PrType.bestRepsAtWeight => '${previous.round()}',
    PrType.estimated1rm => '${previous.toStringAsFixed(1)} kg',
  };
  final pct = percent == null ? '' : ', +${percent.toStringAsFixed(1)}%';
  return '$main (was $prevText$pct)';
}

/// A PR row read back from the database.
class StoredPr {
  const StoredPr({
    required this.id,
    required this.variationId,
    required this.variationName,
    required this.exerciseName,
    required this.muscle,
    required this.type,
    required this.value,
    required this.isBaseline,
    required this.achievedAt,
    this.weightKg,
    this.reps,
    this.previousValue,
  });

  final String id;
  final String variationId;
  final String variationName;
  final String exerciseName;
  final MuscleGroup muscle;
  final PrType type;
  final double value;
  final double? weightKg;
  final int? reps;
  final double? previousValue;
  final bool isBaseline;
  final DateTime achievedAt;

  double? get improvementPercent => previousValue == null || previousValue == 0
      ? null
      : (value - previousValue!) / previousValue! * 100;

  String get description => describePr(
        type: type,
        value: value,
        weightKg: weightKg,
        previous: previousValue,
        percent: improvementPercent,
      );

  factory StoredPr.fromRow(Map<String, Object?> r) => StoredPr(
        id: r['id'] as String,
        variationId: r['variation_id'] as String,
        variationName: r['variation_name'] as String,
        exerciseName: r['exercise_name'] as String,
        muscle: MuscleGroup.fromDb(r['muscle_group'] as String),
        type: prTypeFromDb(r['pr_type'] as String),
        value: (r['value'] as num).toDouble(),
        weightKg: (r['weight_kg'] as num?)?.toDouble(),
        reps: r['reps'] as int?,
        previousValue: (r['previous_value'] as num?)?.toDouble(),
        isBaseline: (r['is_baseline'] as int) == 1,
        achievedAt: DateTime.parse(r['achieved_at'] as String).toLocal(),
      );
}

/// A PR just detected (used for the celebration after a workout).
class PrAchievement {
  const PrAchievement(this.variationName, this.pr);
  final String variationName;
  final NewPr pr;

  String get description => describePr(
        type: pr.record.type,
        value: pr.record.value,
        weightKg: pr.record.weightKg,
        previous: pr.previousValue,
        percent: pr.improvementPercent,
      );
}

/// Current bests for one exercise variation.
class VariationPrSummary {
  const VariationPrSummary({
    required this.variationId,
    required this.variationName,
    required this.muscle,
    this.maxWeight,
    this.e1rm,
    this.repsAtWeight = const [],
  });

  final String variationId;
  final String variationName;
  final MuscleGroup muscle;
  final StoredPr? maxWeight;
  final StoredPr? e1rm;

  /// Best reps for each weight, heaviest weight first.
  final List<StoredPr> repsAtWeight;

  static List<VariationPrSummary> summarize(List<StoredPr> all) {
    final byVariation = <String, List<StoredPr>>{};
    for (final p in all) {
      byVariation.putIfAbsent(p.variationId, () => []).add(p);
    }
    final out = <VariationPrSummary>[];
    byVariation.forEach((id, list) {
      StoredPr? best(PrType t) {
        StoredPr? b;
        for (final p in list.where((p) => p.type == t)) {
          if (b == null || p.value > b.value) b = p;
        }
        return b;
      }

      final repsByWeight = <int, StoredPr>{};
      for (final p in list.where((p) => p.type == PrType.bestRepsAtWeight)) {
        final k = ((p.weightKg ?? 0) * 100).round();
        final cur = repsByWeight[k];
        if (cur == null || p.value > cur.value) repsByWeight[k] = p;
      }
      final reps = repsByWeight.values.toList()
        ..sort((a, b) => (b.weightKg ?? 0).compareTo(a.weightKg ?? 0));

      out.add(VariationPrSummary(
        variationId: id,
        variationName: list.first.variationName,
        muscle: list.first.muscle,
        maxWeight: best(PrType.maxWeight),
        e1rm: best(PrType.estimated1rm),
        repsAtWeight: reps,
      ));
    });
    out.sort((a, b) => a.variationName.compareTo(b.variationName));
    return out;
  }
}

import 'progressive_overload_service.dart';

enum PrType { maxWeight, bestRepsAtWeight, estimated1rm }

class PrRecord {
  const PrRecord({
    required this.variationId,
    required this.type,
    required this.value,
    required this.achievedAt,
    this.weightKg,
    this.reps,
    this.isBaseline = false,
  });

  final String variationId;
  final PrType type;
  final double value;
  final DateTime achievedAt;
  final double? weightKg;
  final int? reps;

  /// Baselines are first-ever values; they are stored but not celebrated.
  final bool isBaseline;
}

class NewPr {
  const NewPr(this.record, this.previousValue);
  final PrRecord record;
  final double? previousValue;

  double? get improvementPercent => previousValue == null || previousValue == 0
      ? null
      : (record.value - previousValue!) / previousValue! * 100;

  bool get isCelebration => !record.isBaseline;
}

/// Pure PR detection. Returns NEW records to insert; never mutates history.
/// Caller must pass records for the same exercise variation only.
class PrService {
  static const double _eps = 1e-9;
  static const int maxRepsForE1rm = 12;

  static int _key(double w) => (w * 100).round();

  static List<NewPr> detect({
    required String variationId,
    required List<SetEntry> sets,
    required List<PrRecord> existing,
    required DateTime achievedAt,
  }) {
    final valid = sets.where((s) => s.weightKg > 0 && s.reps > 0).toList();
    if (valid.isEmpty) return [];

    double? curMax;
    double? curE1;
    final curReps = <int, double>{};
    for (final r in existing) {
      switch (r.type) {
        case PrType.maxWeight:
          if (curMax == null || r.value > curMax) curMax = r.value;
        case PrType.estimated1rm:
          if (curE1 == null || r.value > curE1) curE1 = r.value;
        case PrType.bestRepsAtWeight:
          final k = _key(r.weightKg ?? 0);
          final c = curReps[k];
          if (c == null || r.value > c) curReps[k] = r.value;
      }
    }

    final out = <NewPr>[];

    // Max weight.
    final top = ProgressiveOverloadService.bestSet(valid);
    if (curMax == null || top.weightKg > curMax + _eps) {
      out.add(NewPr(
        PrRecord(
          variationId: variationId,
          type: PrType.maxWeight,
          value: top.weightKg,
          weightKg: top.weightKg,
          reps: top.reps,
          achievedAt: achievedAt,
          isBaseline: curMax == null,
        ),
        curMax,
      ));
    }

    // Best reps at each weight.
    final bestByWeight = <int, SetEntry>{};
    for (final s in valid) {
      final k = _key(s.weightKg);
      final b = bestByWeight[k];
      if (b == null || s.reps > b.reps) bestByWeight[k] = s;
    }
    final keys = bestByWeight.keys.toList()..sort();
    for (final k in keys) {
      final s = bestByWeight[k]!;
      final prev = curReps[k];
      if (prev == null || s.reps > prev + _eps) {
        out.add(NewPr(
          PrRecord(
            variationId: variationId,
            type: PrType.bestRepsAtWeight,
            value: s.reps.toDouble(),
            weightKg: s.weightKg,
            reps: s.reps,
            achievedAt: achievedAt,
            isBaseline: prev == null,
          ),
          prev,
        ));
      }
    }

    // Estimated 1RM (reps above the cap are too unreliable for Epley).
    final eligible = valid.where((s) => s.reps <= maxRepsForE1rm).toList();
    if (eligible.isNotEmpty) {
      final best = eligible.reduce((a, b) => a.e1rm >= b.e1rm ? a : b);
      if (curE1 == null || best.e1rm > curE1 + _eps) {
        out.add(NewPr(
          PrRecord(
            variationId: variationId,
            type: PrType.estimated1rm,
            value: best.e1rm,
            weightKg: best.weightKg,
            reps: best.reps,
            achievedAt: achievedAt,
            isBaseline: curE1 == null,
          ),
          curE1,
        ));
      }
    }
    return out;
  }
}

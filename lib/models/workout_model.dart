import 'exercise_model.dart';

class WorkoutSet {
  const WorkoutSet({
    required this.id,
    required this.setNumber,
    required this.weightKg,
    required this.reps,
    required this.isWarmup,
    this.restSeconds,
  });

  final String id;
  final int setNumber;
  final double weightKg;
  final int reps;
  final bool isWarmup;
  final int? restSeconds;

  double get volume => weightKg * reps;
}

class WorkoutEntry {
  const WorkoutEntry({
    required this.id,
    required this.position,
    required this.variation,
    required this.sets,
    this.restSeconds,
    this.notes,
  });

  final String id;
  final int position;
  final ExerciseVariation variation;
  final List<WorkoutSet> sets;
  final int? restSeconds;
  final String? notes;

  List<WorkoutSet> get workingSets => sets.where((s) => !s.isWarmup).toList();
}

class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.performedDate,
    required this.startedAt,
    required this.entries,
    this.endedAt,
    this.name,
    this.notes,
  });

  final String id;
  final DateTime performedDate;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? name;
  final String? notes;
  final List<WorkoutEntry> entries;

  bool get isActive => endedAt == null;

  /// Working sets only (warm-ups excluded).
  int get setCount =>
      entries.fold(0, (sum, e) => sum + e.workingSets.length);

  double get totalVolume => entries.fold(
      0.0,
      (sum, e) =>
          sum + e.workingSets.fold(0.0, (s, set) => s + set.volume));
}

class PreviousPerformance {
  const PreviousPerformance({required this.date, required this.sets});
  final DateTime date;

  /// Working sets only.
  final List<WorkoutSet> sets;
}

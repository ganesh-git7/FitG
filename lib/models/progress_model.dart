import '../services/progressive_overload_service.dart';

/// Working sets of one exercise variation in one completed workout.
class VariationSession {
  const VariationSession(this.date, this.sets);
  final DateTime date;
  final List<SetEntry> sets;
}

class SessionStat {
  const SessionStat({
    required this.date,
    required this.topWeight,
    required this.topReps,
    required this.volume,
    required this.e1rm,
    required this.status,
  });

  final DateTime date;
  final double topWeight;
  final int topReps;
  final double volume;
  final double e1rm;
  final OverloadStatus status;
}

class ProgressSummary {
  const ProgressSummary({
    required this.stats,
    required this.confirmedTrend,
    this.latest,
  });

  /// Oldest first.
  final List<SessionStat> stats;

  /// True only with several sessions and a sustained rise, never from a
  /// single good session.
  final bool confirmedTrend;

  /// Comparison of the latest session with the one before it.
  final OverloadResult? latest;
}

/// How the most recent workout compared with earlier ones, per exercise.
class LastWorkoutOverload {
  const LastWorkoutOverload({
    this.improved = 0,
    this.maintained = 0,
    this.reduced = 0,
    this.volumeOnly = 0,
    this.baseline = 0,
  });

  final int improved;
  final int maintained;
  final int reduced;
  final int volumeOnly;
  final int baseline;

  int get compared => improved + maintained + reduced + volumeOnly;
  int get total => compared + baseline;

  String get headline => compared == 0
      ? 'First time for these exercises: baselines are set.'
      : '$improved of $compared exercises improved vs last time';

  String get details {
    final parts = <String>[
      if (maintained > 0) '$maintained maintained',
      if (reduced > 0) '$reduced lower',
      if (volumeOnly > 0) '$volumeOnly more volume only',
      if (baseline > 0) '$baseline first time',
    ];
    return parts.join(' · ');
  }
}

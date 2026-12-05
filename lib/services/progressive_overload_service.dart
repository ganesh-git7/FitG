import '../core/utilities/format.dart';

class SetEntry {
  const SetEntry(this.weightKg, this.reps);
  final double weightKg;
  final int reps;

  double get volume => weightKg * reps;
  double get e1rm => OneRepMax.epley(weightKg, reps);
}

class OneRepMax {
  /// Epley: 1RM = w * (1 + reps / 30). A single rep is its own 1RM.
  static double epley(double weightKg, int reps) {
    if (weightKg <= 0 || reps <= 0) return 0;
    if (reps == 1) return weightKg;
    return weightKg * (1 + reps / 30.0);
  }
}

enum OverloadStatus {
  firstSession,
  loadIncreased,
  repsIncreased,
  volumeOnlyIncreased,
  maintained,
  reduced,
}

class OverloadResult {
  const OverloadResult({
    required this.status,
    required this.message,
    required this.currentVolume,
    this.previousVolume,
    this.safetyNote,
  });

  final OverloadStatus status;
  final String message;
  final double currentVolume;
  final double? previousVolume;
  final String? safetyNote;

  /// Only load or rep increases on the top set count as progress.
  bool get isProgress =>
      status == OverloadStatus.loadIncreased ||
      status == OverloadStatus.repsIncreased;
}

/// Compares two sessions of the SAME exercise variation (caller's job).
class ProgressiveOverloadService {
  static const double _eps = 1e-9;
  static const double largeJumpPercent = 10.0;

  static double totalVolume(List<SetEntry> sets) =>
      sets.fold(0.0, (sum, s) => sum + s.volume);

  /// Heaviest set; ties broken by more reps.
  static SetEntry bestSet(List<SetEntry> sets) => sets.reduce((a, b) {
        if (a.weightKg > b.weightKg + _eps) return a;
        if (b.weightKg > a.weightKg + _eps) return b;
        return a.reps >= b.reps ? a : b;
      });

  static OverloadResult compare({
    required List<SetEntry> current,
    List<SetEntry>? previous,
  }) {
    if (current.isEmpty) {
      throw ArgumentError('current must contain at least one working set');
    }
    final curVol = totalVolume(current);
    if (previous == null || previous.isEmpty) {
      return OverloadResult(
        status: OverloadStatus.firstSession,
        message: 'First recorded session for this exercise. '
            'This is your baseline to beat next time.',
        currentVolume: curVol,
      );
    }

    final cur = bestSet(current);
    final prev = bestSet(previous);
    final prevVol = totalVolume(previous);
    final last = 'Last session: ${fmt(prev.weightKg)} kg × ${prev.reps} reps';
    final now = 'This session: ${fmt(cur.weightKg)} kg × ${cur.reps} reps';

    OverloadResult make(OverloadStatus s, String msg, {String? safety}) =>
        OverloadResult(
          status: s,
          message: msg,
          currentVolume: curVol,
          previousVolume: prevVol,
          safetyNote: safety,
        );

    const dipNote = 'Dips are normal (sleep, stress, fatigue). '
        'Recover well, and never train through pain.';

    if (cur.weightKg > prev.weightKg + _eps) {
      final pct = (cur.weightKg - prev.weightKg) / prev.weightKg * 100;
      return make(
        OverloadStatus.loadIncreased,
        '$last\n$now\nGreat! You increased the load by '
        '${fmt(cur.weightKg - prev.weightKg)} kg.',
        safety: pct > largeJumpPercent
            ? 'That is a ${pct.toStringAsFixed(0)}% jump. Large jumps raise '
                'injury risk; prefer small increases (about 2.5-5%).'
            : null,
      );
    }

    if (cur.weightKg < prev.weightKg - _eps) {
      if (curVol > prevVol + _eps) {
        return make(
          OverloadStatus.volumeOnlyIncreased,
          '$last\n$now\nTotal volume rose (${fmt(prevVol)} → ${fmt(curVol)} kg) '
          'with a lighter top set. That is more work, not necessarily '
          'progressive overload.',
        );
      }
      return make(OverloadStatus.reduced, '$last\n$now\n$dipNote');
    }

    // Same top weight.
    final repDiff = cur.reps - prev.reps;
    if (repDiff > 0) {
      return make(
        OverloadStatus.repsIncreased,
        '$last\n$now\nGreat! You improved your repetitions by $repDiff.',
      );
    }
    if (curVol > prevVol + _eps) {
      return make(
        OverloadStatus.volumeOnlyIncreased,
        '$last\n$now\nTotal volume rose (${fmt(prevVol)} → ${fmt(curVol)} kg) '
        'but your top set did not improve. That is more work, not '
        'necessarily progressive overload.',
      );
    }
    if (repDiff < 0) {
      return make(OverloadStatus.reduced, '$last\n$now\n$dipNote');
    }
    return make(
      OverloadStatus.maintained,
      '$last\n$now\nPerformance maintained. Aim for one more rep or a small '
      'weight increase when it feels solid.',
    );
  }

  /// A single better session is not a trend. Requires at least 3 sessions
  /// (oldest first), a positive least-squares slope, and a net gain >= 2%.
  static bool isConfirmedTrend(List<double> e1rmOldestFirst) {
    if (e1rmOldestFirst.length < 3) return false;
    final w = e1rmOldestFirst.length > 6
        ? e1rmOldestFirst.sublist(e1rmOldestFirst.length - 6)
        : e1rmOldestFirst;
    final n = w.length;
    final meanX = (n - 1) / 2.0;
    final meanY = w.reduce((a, b) => a + b) / n;
    var num = 0.0, den = 0.0;
    for (var i = 0; i < n; i++) {
      num += (i - meanX) * (w[i] - meanY);
      den += (i - meanX) * (i - meanX);
    }
    final slope = den == 0 ? 0.0 : num / den;
    return slope > 0 && w.last >= w.first * 1.02;
  }
}

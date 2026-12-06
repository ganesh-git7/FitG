import 'dart:math' as math;

import '../models/progress_model.dart';
import 'progressive_overload_service.dart';

class ProgressService {
  /// [sessions] must be the SAME exercise variation, oldest first, each with
  /// at least one working set.
  static ProgressSummary analyze(List<VariationSession> sessions) {
    final stats = <SessionStat>[];
    OverloadResult? latest;
    for (var i = 0; i < sessions.length; i++) {
      final cur = sessions[i].sets;
      if (cur.isEmpty) continue;
      final prev = i > 0 ? sessions[i - 1].sets : null;
      final r = ProgressiveOverloadService.compare(current: cur, previous: prev);
      final top = ProgressiveOverloadService.bestSet(cur);
      final eligible = cur.where((s) => s.reps <= 12).toList();
      final e1 = (eligible.isEmpty ? cur : eligible)
          .map((s) => s.e1rm)
          .reduce(math.max);
      stats.add(SessionStat(
        date: sessions[i].date,
        topWeight: top.weightKg,
        topReps: top.reps,
        volume: ProgressiveOverloadService.totalVolume(cur),
        e1rm: e1,
        status: r.status,
      ));
      latest = r;
    }
    final trend = ProgressiveOverloadService.isConfirmedTrend(
        stats.map((s) => s.e1rm).toList());
    return ProgressSummary(stats: stats, confirmedTrend: trend, latest: latest);
  }
}

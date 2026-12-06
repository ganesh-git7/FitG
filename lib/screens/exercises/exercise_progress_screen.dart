import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../models/personal_record_model.dart';
import '../../models/progress_model.dart';
import '../../providers/workout_provider.dart';
import '../../services/progressive_overload_service.dart';
import '../../widgets/fit_card.dart';
import '../../widgets/mini_line_chart.dart';

String _statusLabel(OverloadStatus s) => switch (s) {
      OverloadStatus.loadIncreased => 'Heavier',
      OverloadStatus.repsIncreased => 'More reps',
      OverloadStatus.volumeOnlyIncreased => 'More volume',
      OverloadStatus.maintained => 'Maintained',
      OverloadStatus.reduced => 'Lower',
      OverloadStatus.firstSession => 'Baseline',
    };

/// Progress for ONE exercise variation (never mixes variations).
class ExerciseProgressScreen extends StatefulWidget {
  const ExerciseProgressScreen({
    super.key,
    required this.variationId,
    required this.variationName,
  });
  final String variationId;
  final String variationName;

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  ProgressSummary? _summary;
  List<StoredPr> _prs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final wp = context.read<WorkoutProvider>();
    final summary = await wp.progress(widget.variationId);
    final prs = await wp.prsFor(widget.variationId);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _prs = prs;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    return Scaffold(
      appBar: AppBar(title: Text(widget.variationName)),
      body: SafeArea(
        child: s == null
            ? const Center(child: CircularProgressIndicator())
            : s.stats.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No completed workouts with this exercise yet. Finish '
                        'a workout that includes it to see progress here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  )
                : _content(s),
      ),
    );
  }

  Widget _content(ProgressSummary s) {
    final stats = s.stats;
    final e1rms = stats.map((x) => x.e1rm).toList();
    final hasLoad = e1rms.any((v) => v > 0);
    final trendText = s.confirmedTrend
        ? 'Confirmed upward trend: your estimated 1RM has risen across '
            'recent sessions.'
        : stats.length < 3
            ? 'Log at least 3 sessions of this exercise before a trend can be '
                'confirmed.'
            : 'No clear upward trend yet. One better session is progress, '
                'but it takes several to confirm a trend.';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Trend',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              Text(trendText,
                  style: TextStyle(
                      color: s.confirmedTrend
                          ? AppColors.neon
                          : AppColors.textMuted)),
              if (s.latest != null) ...[
                const SizedBox(height: 10),
                const Text('Latest session vs the one before',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(s.latest!.message,
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 13)),
                if (s.latest!.safetyNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(s.latest!.safetyNote!,
                        style: const TextStyle(
                            color: AppColors.warning, fontSize: 13)),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (hasLoad) ...[
          _chartCard('Estimated 1RM (kg)', e1rms),
          const SizedBox(height: 12),
          _chartCard('Top set weight (kg)',
              stats.map((x) => x.topWeight).toList()),
          const SizedBox(height: 12),
        ] else ...[
          const FitCard(
            child: Text(
              'Weight-based charts need a load above 0 kg. Bodyweight '
              'sessions still appear in the list below.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _chartCard('Total volume (kg)', stats.map((x) => x.volume).toList()),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sessions',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              for (final x in stats.reversed) _sessionRow(x),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Personal records',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              if (_prs.isEmpty)
                const Text('None recorded yet.',
                    style: TextStyle(color: AppColors.textMuted)),
              for (final p in _prs)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('${dateLabel(p.achievedAt)}  ·  ${p.description}',
                      style: const TextStyle(fontSize: 13)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Estimated 1RM uses the Epley formula and is an estimate, not a '
          'tested max. Increase weight gradually and never train through pain.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _chartCard(String title, List<double> values) => FitCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            MiniLineChart(values: values),
          ],
        ),
      );

  Widget _sessionRow(SessionStat x) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(dateLabel(x.date),
                  style: const TextStyle(fontSize: 13)),
            ),
            Expanded(
              flex: 3,
              child: Text('${fmt(x.topWeight)} kg × ${x.topReps}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13)),
            ),
            Expanded(
              flex: 3,
              child: Text(_statusLabel(x.status),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13,
                    color: (x.status == OverloadStatus.loadIncreased ||
                            x.status == OverloadStatus.repsIncreased)
                        ? AppColors.neon
                        : x.status == OverloadStatus.reduced
                            ? AppColors.warning
                            : AppColors.textMuted,
                  )),
            ),
          ],
        ),
      );
}

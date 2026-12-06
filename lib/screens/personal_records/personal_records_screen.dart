import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../models/personal_record_model.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/fit_card.dart';
import '../exercises/exercise_progress_screen.dart';

class PersonalRecordsScreen extends StatefulWidget {
  const PersonalRecordsScreen({super.key});

  @override
  State<PersonalRecordsScreen> createState() => _PersonalRecordsScreenState();
}

class _PersonalRecordsScreenState extends State<PersonalRecordsScreen> {
  List<StoredPr> _all = [];
  bool _loading = true;
  String? _variationId;
  bool _showFirst = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await context.read<WorkoutProvider>().allPrs();
    if (!mounted) return;
    setState(() {
      _all = all;
      _loading = false;
    });
  }

  void _openProgress(String id, String name) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ExerciseProgressScreen(variationId: id, variationName: name),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personal records')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _all.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No records yet. Finish a workout to set your first '
                        'records; beating them later earns a PR.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  )
                : _body(),
      ),
    );
  }

  Widget _body() {
    final summaries = VariationPrSummary.summarize(_all);
    final shown = _variationId == null
        ? summaries
        : summaries.where((s) => s.variationId == _variationId).toList();
    final history = _all
        .where((p) => _variationId == null || p.variationId == _variationId)
        .where((p) => _showFirst || !p.isBaseline)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _variationId == null,
                  onSelected: (_) => setState(() => _variationId = null),
                ),
              ),
              for (final s in summaries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s.variationName),
                    selected: _variationId == s.variationId,
                    onSelected: (_) =>
                        setState(() => _variationId = s.variationId),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text('Current records',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final s in shown) ...[
          _SummaryCard(
            summary: s,
            onTap: () => _openProgress(s.variationId, s.variationName),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            const Expanded(
              child: Text('Achievements',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            const Text('Include first records',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            Switch(
              value: _showFirst,
              onChanged: (v) => setState(() => _showFirst = v),
            ),
          ],
        ),
        if (history.isEmpty)
          const Text('No records beaten yet.',
              style: TextStyle(color: AppColors.textMuted)),
        for (final p in history)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  p.isBaseline ? Icons.flag_outlined : Icons.emoji_events,
                  size: 20,
                  color: p.isBaseline ? AppColors.textMuted : AppColors.neon,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.variationName,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(p.description,
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 13)),
                    ],
                  ),
                ),
                Text(dateLabel(p.achievedAt),
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'Records are tracked separately for every exercise variation. If you '
          'edit or delete a past workout, records are re-derived from the '
          'workouts that remain.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.onTap});
  final VariationPrSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: FitCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.variationName,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
            Text(s.muscle.label,
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 6),
            StatRow(
                'Max weight',
                s.maxWeight == null
                    ? '—'
                    : '${fmt(s.maxWeight!.value)} kg · ${dateLabel(s.maxWeight!.achievedAt)}'),
            StatRow(
                'Estimated 1RM',
                s.e1rm == null
                    ? '—'
                    : '${s.e1rm!.value.toStringAsFixed(1)} kg · ${dateLabel(s.e1rm!.achievedAt)}'),
            if (s.repsAtWeight.isNotEmpty) ...[
              const SizedBox(height: 4),
              const Text('Best reps at weight',
                  style:
                      TextStyle(color: AppColors.textMuted, fontSize: 13)),
              for (final r in s.repsAtWeight.take(5))
                StatRow('${fmt(r.weightKg ?? 0)} kg',
                    '${r.value.round()} reps · ${dateLabel(r.achievedAt)}'),
            ],
          ],
        ),
      ),
    );
  }
}

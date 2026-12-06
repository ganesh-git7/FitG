import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../models/workout_model.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/fit_card.dart';
import '../exercises/exercise_library_screen.dart';
import '../personal_records/personal_records_screen.dart';
import 'workout_session_screen.dart';

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  void _open(BuildContext context, String sessionId) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WorkoutSessionScreen(sessionId: sessionId),
    ));
  }

  Future<void> _start(BuildContext context, WorkoutProvider wp) async {
    final id = await wp.startWorkout();
    if (context.mounted) _open(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final active = wp.active;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Workout',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        if (active != null)
          FitCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Workout in progress',
                    style: TextStyle(
                        color: AppColors.neon, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  'Started ${timeLabel(active.startedAt)} · '
                  '${active.entries.length} exercises · ${active.setCount} sets',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => _open(context, active.id),
                  child: const Text('Resume workout'),
                ),
              ],
            ),
          )
        else
          FilledButton(
            onPressed: () => _start(context, wp),
            child: const Text('Start workout'),
          ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const ExerciseLibraryScreen(),
          )),
          child: const Text('Exercise library'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const PersonalRecordsScreen(),
          )),
          child: const Text('Personal records'),
        ),
        const SizedBox(height: 20),
        const Text('History',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (wp.history.isEmpty)
          const Text('No completed workouts yet.',
              style: TextStyle(color: AppColors.textMuted)),
        for (final s in wp.history)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => _open(context, s.id),
              child: FitCard(child: _HistoryTile(session: s, now: now)),
            ),
          ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.session, required this.now});
  final WorkoutSession session;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final names = session.entries.map((e) => e.variation.name).toList();
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' +${names.length - 3} more' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(session.name ?? dayLabel(session.performedDate, now),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16)),
            Text(dayLabel(session.performedDate, now),
                style: const TextStyle(color: AppColors.textMuted)),
          ],
        ),
        const SizedBox(height: 4),
        Text('$shown$more',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 4),
        Text(
          '${session.entries.length} exercises · ${session.setCount} sets · '
          '${fmt(session.totalVolume.roundToDouble())} kg volume',
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }
}

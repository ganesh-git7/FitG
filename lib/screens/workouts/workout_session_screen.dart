import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/dates.dart';
import '../../core/utilities/format.dart';
import '../../models/exercise_model.dart';
import '../../models/workout_model.dart';
import '../../providers/workout_provider.dart';
import '../../services/progressive_overload_service.dart';
import '../../widgets/fit_card.dart';
import '../../widgets/pr_celebration.dart';
import '../exercises/exercise_library_screen.dart';
import '../exercises/exercise_progress_screen.dart';

double? _parseWeight(String s) {
  final w = double.tryParse(s.trim().replaceAll(',', '.'));
  if (w == null || w < 0 || w > 1000) return null;
  return w;
}

int? _parseReps(String s) {
  final r = int.tryParse(s.trim());
  if (r == null || r < 1 || r > 200) return null;
  return r;
}

/// Logs (or edits) one workout. Every change is saved immediately, so
/// nothing is lost if the app closes mid-workout.
class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  late final WorkoutProvider _wp;
  WorkoutSession? _s;
  Map<String, PreviousPerformance?> _prev = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _wp = context.read<WorkoutProvider>();
    _reload();
  }

  Future<void> _reload() async {
    final s = await _wp.session(widget.sessionId);
    if (!mounted) return;
    if (s == null) {
      Navigator.of(context).pop();
      return;
    }
    final prev = <String, PreviousPerformance?>{};
    for (final e in s.entries) {
      prev[e.variation.id] =
          await _wp.previous(e.variation.id, before: s.startedAt);
    }
    if (!mounted) return;
    setState(() {
      _s = s;
      _prev = prev;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
      await _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      _busy = false;
    }
  }

  Future<bool?> _confirm(String title, String body, String action) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action)),
        ],
      ),
    );
  }

  Future<void> _addExercise() async {
    final v = await Navigator.of(context).push<ExerciseVariation>(
      MaterialPageRoute(
        builder: (_) => const ExerciseLibraryScreen(selecting: true),
      ),
    );
    if (v == null) return;
    await _run(() => _wp.addExercise(widget.sessionId, v.id));
  }

  Future<void> _finish() async {
    final s = _s!;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (s.setCount == 0) {
      final ok = await _confirm('Discard empty workout?',
          'No working sets were logged, so this workout will be discarded.',
          'Discard');
      if (ok != true) return;
      await _wp.deleteSession(s.id);
      nav.pop();
      return;
    }
    try {
      final prs = await _wp.finishSession(s.id);
      if (mounted && prs.isNotEmpty) {
        await showPrCelebration(context, prs);
      }
      messenger.showSnackBar(const SnackBar(content: Text('Workout saved')));
      nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not finish: $e')));
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await _confirm('Delete workout?',
        'This removes the whole workout and its sets.', 'Delete');
    if (ok != true) return;
    await _wp.deleteSession(widget.sessionId);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.name ?? 'Workout · ${dayLabel(s.performedDate, now)}'),
        actions: [
          if (s.isActive)
            TextButton(onPressed: _finish, child: const Text('Finish')),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _delete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete workout')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${s.entries.length} exercises · ${s.setCount} working sets · '
              '${fmt(s.totalVolume.roundToDouble())} kg volume',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            for (final e in s.entries) ...[
              _EntryCard(
                key: ValueKey(e.id),
                entry: e,
                previous: _prev[e.variation.id],
                onAddSet: (w, r, warm) => _run(() =>
                    _wp.addSet(widget.sessionId, e.id, w, r, isWarmup: warm)),
                onEditSet: (set, w, r, warm) => _run(() =>
                    _wp.updateSet(widget.sessionId, set.id, w, r, warm)),
                onDeleteSet: (set) =>
                    _run(() => _wp.deleteSet(widget.sessionId, set.id)),
                onMeta: (notes, rest) => _run(() => _wp.updateEntryMeta(
                    widget.sessionId, e.id,
                    notes: notes, restSeconds: rest)),
                onProgress: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ExerciseProgressScreen(
                      variationId: e.variation.id,
                      variationName: e.variation.name,
                    ),
                  ),
                ),
                onRemove: () async {
                  final ok = await _confirm(
                      'Remove exercise?',
                      'Remove ${e.variation.name} and its sets from this '
                          'workout?',
                      'Remove');
                  if (ok == true) {
                    await _run(
                        () => _wp.removeExercise(widget.sessionId, e.id));
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _addExercise,
              child: const Text('Add exercise'),
            ),
            if (s.entries.isEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Add an exercise, then log each set. Tip: warm-up sets are '
                'saved but not counted in volume or progress.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _SetEdit {
  const _SetEdit(this.weight, this.reps, this.warmup);
  final double weight;
  final int reps;
  final bool warmup;
}

class _Meta {
  const _Meta(this.notes, this.rest);
  final String notes;
  final int? rest;
}

class _EntryCard extends StatefulWidget {
  const _EntryCard({
    super.key,
    required this.entry,
    required this.previous,
    required this.onAddSet,
    required this.onEditSet,
    required this.onDeleteSet,
    required this.onMeta,
    required this.onRemove,
    required this.onProgress,
  });

  final WorkoutEntry entry;
  final PreviousPerformance? previous;
  final void Function(double weight, int reps, bool warmup) onAddSet;
  final void Function(WorkoutSet set, double weight, int reps, bool warmup)
      onEditSet;
  final void Function(WorkoutSet set) onDeleteSet;
  final void Function(String notes, int? rest) onMeta;
  final VoidCallback onRemove;
  final VoidCallback onProgress;

  @override
  State<_EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<_EntryCard> {
  final _w = TextEditingController();
  final _r = TextEditingController();
  bool _warm = false;

  @override
  void initState() {
    super.initState();
    final last = widget.entry.sets.isNotEmpty ? widget.entry.sets.last : null;
    final prevSets = widget.previous?.sets;
    final prev = (prevSets != null && prevSets.isNotEmpty) ? prevSets.first : null;
    final src = last ?? prev;
    if (src != null) {
      _w.text = fmt(src.weightKg);
      _r.text = '${src.reps}';
    }
  }

  @override
  void dispose() {
    _w.dispose();
    _r.dispose();
    super.dispose();
  }

  void _step(TextEditingController c, double delta,
      {required double min, bool integer = false}) {
    final cur = double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
    var next = cur + delta;
    if (next < min) next = min;
    c.text = integer ? next.round().toString() : fmt(next);
  }

  void _submit() {
    final w = _parseWeight(_w.text);
    final r = _parseReps(_r.text);
    final messenger = ScaffoldMessenger.of(context);
    if (w == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Enter a weight between 0 and 1000 kg.')));
      return;
    }
    if (r == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Enter reps between 1 and 200.')));
      return;
    }
    widget.onAddSet(w, r, _warm);
  }

  Future<void> _editSet(WorkoutSet set) async {
    final res = await showDialog<_SetEdit>(
      context: context,
      builder: (_) => _EditSetDialog(set: set),
    );
    if (res != null) widget.onEditSet(set, res.weight, res.reps, res.warmup);
  }

  Future<void> _editMeta() async {
    final res = await showDialog<_Meta>(
      context: context,
      builder: (_) => _MetaDialog(
        notes: widget.entry.notes ?? '',
        rest: widget.entry.restSeconds,
      ),
    );
    if (res != null) widget.onMeta(res.notes, res.rest);
  }

  String _lastTime(PreviousPerformance? p) {
    if (p == null) return 'No previous session for this exercise.';
    final sets = p.sets.map((s) => '${fmt(s.weightKg)}×${s.reps}').join(', ');
    return 'Last time (${dayLabel(p.date, DateTime.now())}): $sets  (kg × reps)';
  }

  Widget _stepper(TextEditingController c, String label,
      {required double delta, required double min, bool integer = false}) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () => setState(
              () => _step(c, -delta, min: min, integer: integer)),
          icon: const Icon(Icons.remove),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: c,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.numberWithOptions(decimal: !integer),
            decoration: InputDecoration(labelText: label),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          onPressed: () =>
              setState(() => _step(c, delta, min: min, integer: integer)),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    return FitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.variation.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 17)),
                    Text(
                      e.variation.exerciseName == e.variation.name
                          ? e.variation.muscle.label
                          : '${e.variation.exerciseName} · ${e.variation.muscle.label}',
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'meta') _editMeta();
                  if (v == 'remove') widget.onRemove();
                  if (v == 'progress') widget.onProgress();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'meta', child: Text('Notes & rest')),
                  PopupMenuItem(
                      value: 'progress', child: Text('Progress & PRs')),
                  PopupMenuItem(value: 'remove', child: Text('Remove exercise')),
                ],
              ),
            ],
          ),
          if ((e.notes ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Note: ${e.notes}',
                  style: const TextStyle(
                      fontStyle: FontStyle.italic, fontSize: 13)),
            ),
          if (e.restSeconds != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('Rest: ${e.restSeconds} s',
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 13)),
            ),
          const SizedBox(height: 8),
          for (var i = 0; i < e.sets.length; i++)
            InkWell(
              onTap: () => _editSet(e.sets[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                        width: 28,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                color: AppColors.textMuted))),
                    Expanded(
                      child: Text(
                        '${fmt(e.sets[i].weightKg)} kg × ${e.sets[i].reps}'
                        '${e.sets[i].isWarmup ? '   · warm-up' : ''}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: e.sets[i].isWarmup
                              ? AppColors.textMuted
                              : Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => widget.onDeleteSet(e.sets[i]),
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'Delete set',
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          _Comparison(entry: e, previous: widget.previous, lastTime: _lastTime),
          const Divider(height: 24),
          _stepper(_w, 'Weight (kg)', delta: 2.5, min: 0),
          const SizedBox(height: 10),
          _stepper(_r, 'Reps', delta: 1, min: 1, integer: true),
          const SizedBox(height: 10),
          Row(
            children: [
              FilterChip(
                label: const Text('Warm-up'),
                selected: _warm,
                onSelected: (v) => setState(() => _warm = v),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52)),
                  onPressed: _submit,
                  child: const Text('Add set'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({
    required this.entry,
    required this.previous,
    required this.lastTime,
  });
  final WorkoutEntry entry;
  final PreviousPerformance? previous;
  final String Function(PreviousPerformance?) lastTime;

  @override
  Widget build(BuildContext context) {
    final working = entry.workingSets
        .map((s) => SetEntry(s.weightKg, s.reps))
        .toList();
    if (working.isEmpty) {
      return Text(lastTime(previous),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13));
    }
    final prevSets = previous?.sets.map((s) => SetEntry(s.weightKg, s.reps)).toList();
    final r = ProgressiveOverloadService.compare(
        current: working, previous: prevSets);

    final String title;
    final Color color;
    switch (r.status) {
      case OverloadStatus.loadIncreased:
      case OverloadStatus.repsIncreased:
        title = 'Strength progress: Improved!';
        color = AppColors.neon;
      case OverloadStatus.volumeOnlyIncreased:
        title = 'More volume';
        color = Colors.white;
      case OverloadStatus.maintained:
        title = 'Maintained';
        color = Colors.white;
      case OverloadStatus.reduced:
        title = 'Lower than last time';
        color = AppColors.warning;
      case OverloadStatus.firstSession:
        title = 'Baseline';
        color = Colors.white;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 2),
        Text(r.message,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        if (r.safetyNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(r.safetyNote!,
                style: const TextStyle(color: AppColors.warning, fontSize: 13)),
          ),
      ],
    );
  }
}

class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({required this.set});
  final WorkoutSet set;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late final TextEditingController _w =
      TextEditingController(text: fmt(widget.set.weightKg));
  late final TextEditingController _r =
      TextEditingController(text: '${widget.set.reps}');
  late bool _warm = widget.set.isWarmup;
  String? _err;

  @override
  void dispose() {
    _w.dispose();
    _r.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit set'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _w,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Weight (kg)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _r,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Reps'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _warm,
            onChanged: (v) => setState(() => _warm = v ?? false),
            title: const Text('Warm-up set'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_err != null)
            Text(_err!, style: const TextStyle(color: AppColors.warning)),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            final w = _parseWeight(_w.text);
            final r = _parseReps(_r.text);
            if (w == null || r == null) {
              setState(() => _err = 'Weight 0-1000 kg, reps 1-200.');
              return;
            }
            Navigator.pop(context, _SetEdit(w, r, _warm));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _MetaDialog extends StatefulWidget {
  const _MetaDialog({required this.notes, required this.rest});
  final String notes;
  final int? rest;

  @override
  State<_MetaDialog> createState() => _MetaDialogState();
}

class _MetaDialogState extends State<_MetaDialog> {
  late final TextEditingController _n = TextEditingController(text: widget.notes);
  late final TextEditingController _rest =
      TextEditingController(text: widget.rest?.toString() ?? '');
  String? _err;

  @override
  void dispose() {
    _n.dispose();
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Notes & rest'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _n,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Notes (form cues, pain, how it felt)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _rest,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Rest (seconds)'),
          ),
          if (_err != null)
            Text(_err!, style: const TextStyle(color: AppColors.warning)),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            final txt = _rest.text.trim();
            int? rest;
            if (txt.isNotEmpty) {
              rest = int.tryParse(txt);
              if (rest == null || rest < 0 || rest > 3600) {
                setState(() => _err = 'Rest must be 0-3600 seconds.');
                return;
              }
            }
            Navigator.pop(context, _Meta(_n.text, rest));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

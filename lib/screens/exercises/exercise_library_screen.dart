import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';
import '../../providers/workout_provider.dart';
import 'exercise_progress_screen.dart';

/// Browse the exercise library, or pick a variation when [selecting] is true
/// (the chosen [ExerciseVariation] is returned via Navigator.pop).
class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key, this.selecting = false});
  final bool selecting;

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final _q = TextEditingController();
  late final WorkoutProvider _wp;
  MuscleGroup? _muscle;
  List<ExerciseVariation> _results = [];
  bool _loading = true;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _wp = context.read<WorkoutProvider>();
    _run();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final seq = ++_seq;
    final r = await _wp.search(_q.text, muscle: _muscle);
    if (!mounted || seq != _seq) return;
    setState(() {
      _results = r;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final v = await Navigator.of(context).push<ExerciseVariation>(
      MaterialPageRoute(builder: (_) => const CustomExerciseScreen()),
    );
    if (v == null || !mounted) return;
    if (widget.selecting) {
      Navigator.of(context).pop(v);
    } else {
      await _run();
    }
  }

  Future<void> _confirmDelete(ExerciseVariation v) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete custom exercise?'),
        content: Text('"${v.name}" will be removed from your library.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _wp.deleteCustom(v.id);
      await _run();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('This exercise is used in logged workouts, so it '
            'cannot be deleted.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selecting ? 'Choose exercise' : 'Exercise library'),
        actions: [
          IconButton(
            onPressed: _create,
            icon: const Icon(Icons.add),
            tooltip: 'Create custom exercise',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _q,
                onChanged: (_) => _run(),
                decoration: const InputDecoration(
                  hintText: 'Search exercises',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: _muscle == null,
                      onSelected: (_) {
                        setState(() => _muscle = null);
                        _run();
                      },
                    ),
                  ),
                  for (final m in MuscleGroup.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(m.label),
                        selected: _muscle == m,
                        onSelected: (_) {
                          setState(() => _muscle = m);
                          _run();
                        },
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _results.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('No exercises found.',
                                    style: TextStyle(
                                        color: AppColors.textMuted)),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: _create,
                                  child: const Text('Create custom exercise'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _results.length,
                          itemBuilder: (context, i) {
                            final v = _results[i];
                            final family = v.exerciseName == v.name
                                ? ''
                                : '${v.exerciseName} · ';
                            return ListTile(
                              title: Text(v.name),
                              subtitle: Text('$family${v.muscle.label}',
                                  style: const TextStyle(fontSize: 12)),
                              trailing: v.isCustom
                                  ? const Text('Custom',
                                      style: TextStyle(
                                          color: AppColors.neon, fontSize: 12))
                                  : null,
                              onTap: widget.selecting
                                  ? () => Navigator.of(context).pop(v)
                                  : () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              ExerciseProgressScreen(
                                            variationId: v.id,
                                            variationName: v.name,
                                          ),
                                        ),
                                      ),
                              onLongPress:
                                  v.isCustom ? () => _confirmDelete(v) : null,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Creates a custom exercise and/or variation. If the exercise name already
/// exists, the new variation is added under it.
class CustomExerciseScreen extends StatefulWidget {
  const CustomExerciseScreen({super.key});

  @override
  State<CustomExerciseScreen> createState() => _CustomExerciseScreenState();
}

class _CustomExerciseScreenState extends State<CustomExerciseScreen> {
  final _exercise = TextEditingController();
  final _variation = TextEditingController();
  MuscleGroup _muscle = MuscleGroup.chest;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _exercise.dispose();
    _variation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final ex = _exercise.text.trim();
    var vn = _variation.text.trim();
    if (vn.isEmpty) vn = ex;
    if (ex.isEmpty) {
      setState(() => _error = 'Enter an exercise name.');
      return;
    }
    if (ex.length > 60 || vn.length > 60) {
      setState(() => _error = 'Names must be 60 characters or fewer.');
      return;
    }
    final wp = context.read<WorkoutProvider>();
    final nav = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final v = await wp.createCustom(
        exerciseName: ex,
        muscle: _muscle,
        variationName: vn,
      );
      nav.pop(v);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is StateError ? e.message : 'Could not save: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Custom exercise')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: _exercise,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Exercise (e.g. Bench Press)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _variation,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Variation (e.g. Close-Grip Bench Press)',
                helperText: 'Leave blank to use the exercise name.',
              ),
            ),
            const SizedBox(height: 16),
            const Text('Muscle group',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final m in MuscleGroup.values)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: _muscle == m,
                    onSelected: (_) => setState(() => _muscle = m),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'If the exercise name already exists, its muscle group is kept. '
              'Progress and PRs are tracked per variation.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.warning)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Save exercise'),
            ),
          ],
        ),
      ),
    );
  }
}

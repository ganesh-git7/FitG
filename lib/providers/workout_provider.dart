import 'package:flutter/foundation.dart';

import '../core/utilities/dates.dart';
import '../database/pr_repository.dart';
import '../database/workout_repository.dart';
import '../models/exercise_model.dart';
import '../models/personal_record_model.dart';
import '../models/progress_model.dart';
import '../models/workout_model.dart';
import '../services/exercise_library.dart';
import '../services/progress_service.dart';
import '../services/progressive_overload_service.dart';

class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider(this._repo, this._prRepo);

  final WorkoutRepository _repo;
  final PrRepository _prRepo;

  bool loading = true;

  /// In-progress workout, if any.
  WorkoutSession? active;

  /// Completed workouts, newest first.
  List<WorkoutSession> history = [];

  /// Most recent beaten personal records (baselines excluded).
  List<StoredPr> recentPrs = [];

  /// How the last completed workout compared with earlier ones.
  LastWorkoutOverload? lastOverload;

  WorkoutSession? get lastCompleted => history.isEmpty ? null : history.first;

  bool get workedOutToday {
    final now = DateTime.now();
    final all = [if (active != null) active!, ...history];
    return all.any((s) => isSameDay(s.performedDate, now) && s.setCount > 0);
  }

  Future<void> load() async {
    await _repo.seedLibrary(exerciseLibrary);
    active = await _repo.getActiveSession();
    // Workouts finished before PR tracking existed have no records yet:
    // derive them once from the saved history.
    final hist = await _repo.listSessions();
    if (hist.isNotEmpty && (await _prRepo.allStored()).isEmpty) {
      await _rebuildPrs();
    }
    await _refreshDerived();
    loading = false;
    notifyListeners();
  }

  Future<void> _refreshDerived() async {
    history = await _repo.listSessions();
    recentPrs = await _prRepo.recent(limit: 3);
    lastOverload = await _computeLastOverload();
  }

  Future<LastWorkoutOverload?> _computeLastOverload() async {
    final last = lastCompleted;
    if (last == null) return null;
    var improved = 0, maintained = 0, reduced = 0, volumeOnly = 0, baseline = 0;
    for (final e in last.entries) {
      final working = e.workingSets;
      if (working.isEmpty) continue;
      final prev =
          await _repo.previousPerformance(e.variation.id, last.startedAt);
      final r = ProgressiveOverloadService.compare(
        current: working.map((s) => SetEntry(s.weightKg, s.reps)).toList(),
        previous: prev?.sets.map((s) => SetEntry(s.weightKg, s.reps)).toList(),
      );
      switch (r.status) {
        case OverloadStatus.loadIncreased:
        case OverloadStatus.repsIncreased:
          improved++;
        case OverloadStatus.maintained:
          maintained++;
        case OverloadStatus.reduced:
          reduced++;
        case OverloadStatus.volumeOnlyIncreased:
          volumeOnly++;
        case OverloadStatus.firstSession:
          baseline++;
      }
    }
    return LastWorkoutOverload(
      improved: improved,
      maintained: maintained,
      reduced: reduced,
      volumeOnly: volumeOnly,
      baseline: baseline,
    );
  }

  Future<void> _rebuildPrs() async {
    final all = (await _repo.listSessions(limit: 100000)).reversed.toList();
    await _prRepo.rebuildAll(all);
  }

  Future<String> startWorkout() async {
    final existing = active ?? await _repo.getActiveSession();
    if (existing != null) {
      active = existing;
      notifyListeners();
      return existing.id;
    }
    final id = await _repo.createSession();
    active = await _repo.getActiveSession();
    notifyListeners();
    return id;
  }

  Future<WorkoutSession?> session(String id) => _repo.getSession(id);

  Future<PreviousPerformance?> previous(String variationId,
          {required DateTime before}) =>
      _repo.previousPerformance(variationId, before);

  /// After any edit. Editing a COMPLETED workout re-derives the PRs.
  Future<void> _after(String sessionId) async {
    active = await _repo.getActiveSession();
    if (active?.id != sessionId) {
      await _rebuildPrs();
      await _refreshDerived();
    }
    notifyListeners();
  }

  Future<void> addExercise(String sessionId, String variationId) async {
    await _repo.addEntry(sessionId, variationId);
    await _after(sessionId);
  }

  Future<void> removeExercise(String sessionId, String entryId) async {
    await _repo.removeEntry(entryId);
    await _after(sessionId);
  }

  Future<void> updateEntryMeta(String sessionId, String entryId,
      {String? notes, int? restSeconds}) async {
    await _repo.updateEntryMeta(entryId, notes: notes, restSeconds: restSeconds);
    await _after(sessionId);
  }

  Future<void> addSet(String sessionId, String entryId, double weightKg,
      int reps, {bool isWarmup = false}) async {
    await _repo.addSet(entryId, weightKg, reps, isWarmup: isWarmup);
    await _after(sessionId);
  }

  Future<void> updateSet(String sessionId, String setId, double weightKg,
      int reps, bool isWarmup) async {
    await _repo.updateSet(setId, weightKg, reps, isWarmup);
    await _after(sessionId);
  }

  Future<void> deleteSet(String sessionId, String setId) async {
    await _repo.deleteSet(setId);
    await _after(sessionId);
  }

  /// Finishes the workout, records PRs, and returns the records that were
  /// actually beaten (for the celebration). First-time baselines are stored
  /// but not returned.
  Future<List<PrAchievement>> finishSession(String id) async {
    await _repo.finishSession(id);
    final s = await _repo.getSession(id);
    var found = <PrAchievement>[];
    if (s != null) found = await _prRepo.recordForSession(s);
    active = await _repo.getActiveSession();
    await _refreshDerived();
    notifyListeners();
    return found.where((a) => a.pr.isCelebration).toList();
  }

  Future<void> deleteSession(String id) async {
    await _repo.softDeleteSession(id);
    active = await _repo.getActiveSession();
    await _rebuildPrs();
    await _refreshDerived();
    notifyListeners();
  }

  // ----------------------------------------------------------- PRs/progress

  Future<List<StoredPr>> allPrs() => _prRepo.allStored();

  Future<List<StoredPr>> prsFor(String variationId) =>
      _prRepo.forVariation(variationId);

  Future<ProgressSummary> progress(String variationId) async =>
      ProgressService.analyze(await _repo.variationHistory(variationId));

  // ---------------------------------------------------------------- library

  Future<List<ExerciseVariation>> search(String query, {MuscleGroup? muscle}) =>
      _repo.searchVariations(query: query, muscle: muscle);

  Future<ExerciseVariation> createCustom({
    required String exerciseName,
    required MuscleGroup muscle,
    required String variationName,
  }) =>
      _repo.createCustomVariation(
        exerciseName: exerciseName,
        muscle: muscle,
        variationName: variationName,
      );

  Future<void> deleteCustom(String variationId) =>
      _repo.deleteCustomVariation(variationId);
}

import 'package:flutter/foundation.dart';

import '../core/utilities/dates.dart';
import '../database/workout_repository.dart';
import '../models/exercise_model.dart';
import '../models/workout_model.dart';
import '../services/exercise_library.dart';

class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider(this._repo);

  final WorkoutRepository _repo;

  bool loading = true;

  /// In-progress workout, if any.
  WorkoutSession? active;

  /// Completed workouts, newest first.
  List<WorkoutSession> history = [];

  WorkoutSession? get lastCompleted => history.isEmpty ? null : history.first;

  bool get workedOutToday {
    final now = DateTime.now();
    final all = [if (active != null) active!, ...history];
    return all.any((s) => isSameDay(s.performedDate, now) && s.setCount > 0);
  }

  Future<void> load() async {
    await _repo.seedLibrary(exerciseLibrary);
    active = await _repo.getActiveSession();
    history = await _repo.listSessions();
    loading = false;
    notifyListeners();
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

  Future<void> _after(String sessionId) async {
    active = await _repo.getActiveSession();
    if (active?.id != sessionId) history = await _repo.listSessions();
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

  Future<void> finishSession(String id) async {
    await _repo.finishSession(id);
    active = await _repo.getActiveSession();
    history = await _repo.listSessions();
    notifyListeners();
  }

  Future<void> deleteSession(String id) async {
    await _repo.softDeleteSession(id);
    active = await _repo.getActiveSession();
    history = await _repo.listSessions();
    notifyListeners();
  }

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

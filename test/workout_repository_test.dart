// Needs native SQLite on the host (same as the other database tests).
import 'package:fitg/database/database_helper.dart';
import 'package:fitg/database/workout_repository.dart';
import 'package:fitg/models/exercise_model.dart';
import 'package:fitg/services/exercise_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;
  late WorkoutRepository repo;

  setUp(() async {
    db = DatabaseHelper.inMemory();
    repo = WorkoutRepository(db);
    await repo.seedLibrary(exerciseLibrary);
  });
  tearDown(() => db.close());

  Future<ExerciseVariation> variation(String name) async =>
      (await repo.searchVariations(query: name))
          .firstWhere((v) => v.name == name);

  test('seed is idempotent', () async {
    final total = exerciseLibrary.fold<int>(0, (s, e) => s + e.variations.length);
    expect((await repo.searchVariations()).length, total);
    await repo.seedLibrary(exerciseLibrary);
    expect((await repo.searchVariations()).length, total);
  });

  test('search by muscle and words', () async {
    final chest = await repo.searchVariations(muscle: MuscleGroup.chest);
    expect(chest, isNotEmpty);
    expect(chest.every((v) => v.muscle == MuscleGroup.chest), isTrue);

    final r = await repo.searchVariations(query: 'dumbbell press');
    expect(r.any((v) => v.name == 'Incline Dumbbell Press'), isTrue);
    expect(await repo.searchVariations(query: 'zzzqq'), isEmpty);
  });

  test('custom variation: new exercise, existing exercise, duplicates', () async {
    final a = await repo.createCustomVariation(
      exerciseName: 'Zercher Squat',
      muscle: MuscleGroup.legs,
      variationName: 'Zercher Squat',
    );
    expect(a.isCustom, isTrue);
    expect(a.muscle, MuscleGroup.legs);

    final b = await repo.createCustomVariation(
      exerciseName: 'bench press', // existing, case-insensitive
      muscle: MuscleGroup.legs, // ignored: existing muscle group wins
      variationName: 'Close-Grip Bench Press',
    );
    expect(b.muscle, MuscleGroup.chest);
    expect(b.exerciseName, 'Bench Press');

    expect(
      () => repo.createCustomVariation(
        exerciseName: 'Bench Press',
        muscle: MuscleGroup.chest,
        variationName: 'close-grip bench press',
      ),
      throwsStateError,
    );
  });

  test('session lifecycle, previous performance, warm-ups excluded', () async {
    final v = await variation('Barbell Bench Press');
    final s1 = await repo.createSession();
    final e1 = await repo.addEntry(s1, v.id);
    expect(await repo.addEntry(s1, v.id), e1); // no duplicate entry

    await repo.addSet(e1, 50, 8);
    await repo.addSet(e1, 20, 12, isWarmup: true);
    await repo.addSet(e1, 50, 8);

    var s = (await repo.getSession(s1))!;
    expect(s.entries.single.sets.map((x) => x.setNumber), [1, 2, 3]);
    expect(s.setCount, 2);
    expect(s.totalVolume, 800);
    expect((await repo.getActiveSession())!.id, s1);

    await repo.finishSession(s1);
    expect(await repo.getActiveSession(), isNull);
    expect((await repo.listSessions()).length, 1);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    final s2 = await repo.createSession();
    final started = (await repo.getSession(s2))!.startedAt;

    final prev = await repo.previousPerformance(v.id, started);
    expect(prev, isNotNull);
    expect(prev!.sets.length, 2); // warm-up excluded
    expect(prev.sets.first.weightKg, 50);

    // A different variation has no history.
    final other = await variation('Incline Dumbbell Press');
    expect(await repo.previousPerformance(other.id, started), isNull);

    // The first session has nothing before it.
    final firstStart = (await repo.getSession(s1))!.startedAt;
    expect(await repo.previousPerformance(v.id, firstStart), isNull);
  });

  test('edit, delete set, remove entry, soft delete session', () async {
    final v = await variation('Barbell Row');
    final sid = await repo.createSession();
    final eid = await repo.addEntry(sid, v.id);
    final set1 = await repo.addSet(eid, 40, 10);
    await repo.addSet(eid, 40, 9);

    await repo.updateSet(set1, 45, 10, false);
    var s = (await repo.getSession(sid))!;
    expect(s.entries.single.sets.first.weightKg, 45);

    await repo.deleteSet(set1);
    s = (await repo.getSession(sid))!;
    expect(s.entries.single.sets.length, 1);

    await repo.updateEntryMeta(eid, notes: ' felt good ', restSeconds: 90);
    s = (await repo.getSession(sid))!;
    expect(s.entries.single.notes, 'felt good');
    expect(s.entries.single.restSeconds, 90);

    await repo.removeEntry(eid);
    s = (await repo.getSession(sid))!;
    expect(s.entries, isEmpty);

    await repo.softDeleteSession(sid);
    expect(await repo.getSession(sid), isNull);
    expect(await repo.getActiveSession(), isNull);
  });

  test('set validation', () async {
    final v = await variation('Leg Press');
    final sid = await repo.createSession();
    final eid = await repo.addEntry(sid, v.id);
    expect(() => repo.addSet(eid, -1, 5), throwsArgumentError);
    expect(() => repo.addSet(eid, 50, 0), throwsArgumentError);
    expect(() => repo.addSet(eid, 5000, 5), throwsArgumentError);
  });

  test('deleting custom exercises', () async {
    final c = await repo.createCustomVariation(
      exerciseName: 'Odd Lift',
      muscle: MuscleGroup.fullBody,
      variationName: 'Odd Lift',
    );
    await repo.deleteCustomVariation(c.id);
    expect(await repo.searchVariations(query: 'Odd Lift'), isEmpty);

    // Used in a workout -> cannot delete.
    final used = await repo.createCustomVariation(
      exerciseName: 'Used Lift',
      muscle: MuscleGroup.back,
      variationName: 'Used Lift',
    );
    final sid = await repo.createSession();
    await repo.addEntry(sid, used.id);
    expect(() => repo.deleteCustomVariation(used.id), throwsA(isA<Exception>()));

    // Built-in exercises are never deleted.
    final builtin = await variation('Leg Press');
    await repo.deleteCustomVariation(builtin.id);
    expect(await repo.searchVariations(query: 'Leg Press'), isNotEmpty);
  });
}

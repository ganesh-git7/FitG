// Needs native SQLite on the host (same as the other database tests).
import 'package:fitg/database/database_helper.dart';
import 'package:fitg/database/pr_repository.dart';
import 'package:fitg/database/workout_repository.dart';
import 'package:fitg/models/exercise_model.dart';
import 'package:fitg/models/personal_record_model.dart';
import 'package:fitg/services/exercise_library.dart';
import 'package:fitg/services/pr_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;
  late WorkoutRepository workouts;
  late PrRepository prs;
  late ExerciseVariation bench;
  late ExerciseVariation curl;

  setUp(() async {
    db = DatabaseHelper.inMemory();
    workouts = WorkoutRepository(db);
    prs = PrRepository(db);
    await workouts.seedLibrary(exerciseLibrary);
    bench = (await workouts.searchVariations(query: 'Barbell Bench Press')).first;
    curl = (await workouts.searchVariations(query: 'Barbell Curl')).first;
  });
  tearDown(() => db.close());

  /// Logs and finishes a workout, then records PRs like the app does.
  Future<List<PrAchievement>> logSession(
      ExerciseVariation v, List<List<num>> sets) async {
    final sid = await workouts.createSession();
    final eid = await workouts.addEntry(sid, v.id);
    for (final s in sets) {
      await workouts.addSet(eid, s[0].toDouble(), s[1].toInt());
    }
    await workouts.finishSession(sid);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return prs.recordForSession((await workouts.getSession(sid))!);
  }

  test('first session only creates baselines', () async {
    final found = await logSession(bench, [[50, 8], [50, 8]]);
    expect(found, isNotEmpty);
    expect(found.every((a) => a.pr.record.isBaseline), isTrue);
    expect(found.any((a) => a.pr.isCelebration), isFalse);
    expect(await prs.recent(), isEmpty);
    expect((await prs.allStored()).length, 3); // max weight, reps@50, e1RM
  });

  test('beating a record is appended, history is never overwritten', () async {
    await logSession(bench, [[50, 8], [50, 8]]);
    final found = await logSession(bench, [[50, 10]]);
    final celebrated = found.where((a) => a.pr.isCelebration).toList();
    expect(celebrated.map((a) => a.pr.record.type).toSet(),
        {PrType.bestRepsAtWeight, PrType.estimated1rm});

    final all = await prs.allStored();
    expect(all.length, 5); // 3 baselines + 2 new, nothing replaced
    final reps = all.firstWhere(
        (p) => p.type == PrType.bestRepsAtWeight && !p.isBaseline);
    expect(reps.value, 10);
    expect(reps.previousValue, 8);
    expect(reps.improvementPercent, closeTo(25, 1e-9));
    expect((await prs.recent()).length, 2);
  });

  test('records are kept per variation', () async {
    await logSession(bench, [[50, 8]]);
    await logSession(curl, [[20, 10]]);
    expect((await prs.forVariation(bench.id)).every((p) => p.variationId == bench.id), isTrue);
    expect((await prs.forVariation(curl.id)).length, 3);
    // A lighter set on a different exercise is not a PR for the first.
    final found = await logSession(curl, [[20, 10]]);
    expect(found, isEmpty);
  });

  test('rebuildAll reproduces the same records', () async {
    await logSession(bench, [[50, 8], [50, 8]]);
    await logSession(bench, [[50, 10]]);
    final before = (await prs.allStored())
        .map((p) => '${p.type}|${p.value}|${p.isBaseline}')
        .toList()
      ..sort();

    final all = (await workouts.listSessions()).reversed.toList();
    await prs.rebuildAll(all);
    final after = (await prs.allStored())
        .map((p) => '${p.type}|${p.value}|${p.isBaseline}')
        .toList()
      ..sort();
    expect(after, before);
  });

  test('deleting a workout removes the records it created', () async {
    await logSession(bench, [[50, 8]]);
    final second = await workouts.createSession();
    final eid = await workouts.addEntry(second, bench.id);
    await workouts.addSet(eid, 60, 5);
    await workouts.finishSession(second);
    await prs.recordForSession((await workouts.getSession(second))!);
    expect((await prs.allStored()).any((p) => p.type == PrType.maxWeight && p.value == 60), isTrue);

    await workouts.softDeleteSession(second);
    await prs.rebuildAll((await workouts.listSessions()).reversed.toList());
    final left = await prs.allStored();
    expect(left.any((p) => p.value == 60), isFalse);
    expect(left.length, 3);
    expect(left.every((p) => p.isBaseline), isTrue);
  });

  test('progress history only includes completed working sets', () async {
    await logSession(bench, [[50, 8]]);
    final sid = await workouts.createSession(); // left unfinished
    final eid = await workouts.addEntry(sid, bench.id);
    await workouts.addSet(eid, 80, 3);
    final h = await workouts.variationHistory(bench.id);
    expect(h.length, 1);
    expect(h.single.sets.single.weightKg, 50);
  });
}

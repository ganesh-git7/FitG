import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/utilities/dates.dart';
import '../models/exercise_model.dart';
import '../models/workout_model.dart';
import '../models/progress_model.dart';
import '../services/progressive_overload_service.dart';
import '../services/exercise_library.dart';
import 'database_helper.dart';

class WorkoutRepository {
  WorkoutRepository(this._helper);

  final DatabaseHelper _helper;
  static const Uuid _uuid = Uuid();

  /// Always millisecond precision so timestamps compare correctly as text.
  static String _ts(DateTime d) =>
      DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch, isUtc: true)
          .toIso8601String();
  static String _now() => _ts(DateTime.now());

  static String _escapeLike(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  // ---------------------------------------------------------------- library

  /// Idempotent: existing exercises/variations (matched by name) are kept.
  Future<void> seedLibrary(List<SeedExercise> seeds) async {
    final db = await _helper.database;
    final now = _now();
    await db.transaction((txn) async {
      for (final s in seeds) {
        final exRows = await txn.query('exercises',
            columns: ['id'], where: 'name = ?', whereArgs: [s.name]);
        final String exId;
        if (exRows.isEmpty) {
          exId = 'ex_${slugify(s.name)}';
          await txn.insert('exercises', {
            'id': exId,
            'name': s.name,
            'muscle_group': s.muscle.db,
            'is_custom': 0,
            'created_at': now,
            'updated_at': now,
          });
        } else {
          exId = exRows.first['id'] as String;
        }
        for (final v in s.variations) {
          final vr = await txn.query('exercise_variations',
              columns: ['id'],
              where: 'exercise_id = ? AND name = ?',
              whereArgs: [exId, v]);
          if (vr.isEmpty) {
            await txn.insert('exercise_variations', {
              'id': 'var_${slugify(s.name)}__${slugify(v)}',
              'exercise_id': exId,
              'name': v,
              'is_custom': 0,
              'created_at': now,
              'updated_at': now,
            });
          }
        }
      }
    });
  }

  Future<List<ExerciseVariation>> searchVariations({
    String query = '',
    MuscleGroup? muscle,
    int limit = 300,
  }) async {
    final db = await _helper.database;
    final where = <String>['v.deleted_at IS NULL', 'x.deleted_at IS NULL'];
    final args = <Object?>[];
    if (muscle != null) {
      where.add('x.muscle_group = ?');
      args.add(muscle.db);
    }
    final words =
        query.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    for (final w in words) {
      where.add("(v.name || ' ' || x.name) LIKE ? ESCAPE '\\'");
      args.add('%${_escapeLike(w)}%');
    }
    final whereSql = where.join(' AND ');
    final rows = await db.rawQuery('''
      SELECT v.id, v.exercise_id, v.name, v.is_custom,
             x.name AS exercise_name, x.muscle_group
      FROM exercise_variations v
      JOIN exercises x ON x.id = v.exercise_id
      WHERE $whereSql
      ORDER BY v.is_custom DESC, v.name COLLATE NOCASE
      LIMIT $limit
    ''', args);
    return rows.map(ExerciseVariation.fromRow).toList();
  }

  /// Creates a variation, and the exercise too if its name is new. If the
  /// exercise already exists, its existing muscle group is used.
  Future<ExerciseVariation> createCustomVariation({
    required String exerciseName,
    required MuscleGroup muscle,
    required String variationName,
  }) async {
    final db = await _helper.database;
    final now = _now();
    return db.transaction((txn) async {
      final existing = await txn.query('exercises',
          where: 'name = ? AND deleted_at IS NULL', whereArgs: [exerciseName]);
      final String exId;
      final String exName;
      final MuscleGroup exMuscle;
      if (existing.isEmpty) {
        exId = _uuid.v4();
        exName = exerciseName;
        exMuscle = muscle;
        await txn.insert('exercises', {
          'id': exId,
          'name': exName,
          'muscle_group': muscle.db,
          'is_custom': 1,
          'created_at': now,
          'updated_at': now,
        });
      } else {
        exId = existing.first['id'] as String;
        exName = existing.first['name'] as String;
        exMuscle = MuscleGroup.fromDb(existing.first['muscle_group'] as String);
      }
      final dup = await txn.query('exercise_variations',
          columns: ['id'],
          where: 'exercise_id = ? AND name = ?',
          whereArgs: [exId, variationName]);
      if (dup.isNotEmpty) {
        throw StateError('"$variationName" already exists for $exName.');
      }
      final vId = _uuid.v4();
      await txn.insert('exercise_variations', {
        'id': vId,
        'exercise_id': exId,
        'name': variationName,
        'is_custom': 1,
        'created_at': now,
        'updated_at': now,
      });
      return ExerciseVariation(
        id: vId,
        exerciseId: exId,
        name: variationName,
        exerciseName: exName,
        muscle: exMuscle,
        isCustom: true,
      );
    });
  }

  /// Throws if the variation is used in any logged workout (foreign key).
  Future<void> deleteCustomVariation(String id) async {
    final db = await _helper.database;
    final rows = await db.query('exercise_variations',
        columns: ['exercise_id'],
        where: 'id = ? AND is_custom = 1',
        whereArgs: [id]);
    if (rows.isEmpty) return;
    final exId = rows.first['exercise_id'] as String;
    await db.delete('exercise_variations', where: 'id = ?', whereArgs: [id]);
    await db.delete('exercises',
        where: 'id = ? AND is_custom = 1 AND NOT EXISTS '
            '(SELECT 1 FROM exercise_variations WHERE exercise_id = ?)',
        whereArgs: [exId, exId]);
  }

  // --------------------------------------------------------------- sessions

  Future<String> createSession({String? name}) async {
    final db = await _helper.database;
    final id = _uuid.v4();
    final now = DateTime.now();
    await db.insert('workout_sessions', {
      'id': id,
      'performed_date': toDateKey(now),
      'started_at': _ts(now),
      'name': name,
      'created_at': _ts(now),
      'updated_at': _ts(now),
    });
    return id;
  }

  Future<WorkoutSession?> getSession(String id) async {
    final db = await _helper.database;
    final rows = await db.query('workout_sessions',
        where: 'id = ? AND deleted_at IS NULL', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return _hydrate(db, rows.first);
  }

  Future<WorkoutSession?> getActiveSession() async {
    final db = await _helper.database;
    final rows = await db.query('workout_sessions',
        where: 'ended_at IS NULL AND deleted_at IS NULL',
        orderBy: 'started_at DESC',
        limit: 1);
    if (rows.isEmpty) return null;
    return _hydrate(db, rows.first);
  }

  /// Completed sessions, newest first.
  Future<List<WorkoutSession>> listSessions({int limit = 50}) async {
    final db = await _helper.database;
    final rows = await db.query('workout_sessions',
        where: 'ended_at IS NOT NULL AND deleted_at IS NULL',
        orderBy: 'started_at DESC',
        limit: limit);
    final out = <WorkoutSession>[];
    for (final r in rows) {
      out.add(await _hydrate(db, r));
    }
    return out;
  }

  Future<void> finishSession(String id) async {
    final db = await _helper.database;
    await db.update(
      'workout_sessions',
      {'ended_at': _now(), 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> softDeleteSession(String id) async {
    final db = await _helper.database;
    await db.update(
      'workout_sessions',
      {'deleted_at': _now(), 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<WorkoutSession> _hydrate(
      DatabaseExecutor db, Map<String, Object?> r) async {
    final id = r['id'] as String;
    final entryRows = await db.rawQuery('''
      SELECT e.id AS entry_id, e.position, e.rest_seconds, e.notes,
             v.id AS vid, v.exercise_id, v.name AS vname, v.is_custom,
             x.name AS exercise_name, x.muscle_group
      FROM workout_exercise_entries e
      JOIN exercise_variations v ON v.id = e.variation_id
      JOIN exercises x ON x.id = v.exercise_id
      WHERE e.session_id = ?
      ORDER BY e.position ASC
    ''', [id]);
    final entries = <WorkoutEntry>[];
    for (final er in entryRows) {
      final setRows = await db.query('workout_sets',
          where: 'entry_id = ?',
          whereArgs: [er['entry_id']],
          orderBy: 'set_number ASC');
      entries.add(WorkoutEntry(
        id: er['entry_id'] as String,
        position: er['position'] as int,
        restSeconds: er['rest_seconds'] as int?,
        notes: er['notes'] as String?,
        variation: ExerciseVariation(
          id: er['vid'] as String,
          exerciseId: er['exercise_id'] as String,
          name: er['vname'] as String,
          exerciseName: er['exercise_name'] as String,
          muscle: MuscleGroup.fromDb(er['muscle_group'] as String),
          isCustom: (er['is_custom'] as int) == 1,
        ),
        sets: setRows.map(_setFromRow).toList(),
      ));
    }
    return WorkoutSession(
      id: id,
      performedDate: DateTime.parse(r['performed_date'] as String),
      startedAt: DateTime.parse(r['started_at'] as String).toLocal(),
      endedAt: r['ended_at'] == null
          ? null
          : DateTime.parse(r['ended_at'] as String).toLocal(),
      name: r['name'] as String?,
      notes: r['notes'] as String?,
      entries: entries,
    );
  }

  static WorkoutSet _setFromRow(Map<String, Object?> s) => WorkoutSet(
        id: s['id'] as String,
        setNumber: s['set_number'] as int,
        weightKg: (s['weight_kg'] as num).toDouble(),
        reps: s['reps'] as int,
        isWarmup: (s['is_warmup'] as int) == 1,
        restSeconds: s['rest_seconds'] as int?,
      );

  // ---------------------------------------------------------------- entries

  /// Returns the existing entry if the variation is already in the session.
  Future<String> addEntry(String sessionId, String variationId) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      final existing = await txn.query('workout_exercise_entries',
          columns: ['id'],
          where: 'session_id = ? AND variation_id = ?',
          whereArgs: [sessionId, variationId]);
      if (existing.isNotEmpty) return existing.first['id'] as String;
      final maxRow = await txn.rawQuery(
          'SELECT COALESCE(MAX(position), -1) AS m '
          'FROM workout_exercise_entries WHERE session_id = ?',
          [sessionId]);
      final pos = (maxRow.first['m'] as int) + 1;
      final id = _uuid.v4();
      await txn.insert('workout_exercise_entries', {
        'id': id,
        'session_id': sessionId,
        'variation_id': variationId,
        'position': pos,
      });
      return id;
    });
  }

  Future<void> removeEntry(String entryId) async {
    final db = await _helper.database;
    await db.delete('workout_exercise_entries',
        where: 'id = ?', whereArgs: [entryId]);
  }

  Future<void> updateEntryMeta(String entryId,
      {String? notes, int? restSeconds}) async {
    final db = await _helper.database;
    await db.update(
      'workout_exercise_entries',
      {
        'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
        'rest_seconds': restSeconds,
      },
      where: 'id = ?',
      whereArgs: [entryId],
    );
  }

  // ------------------------------------------------------------------- sets

  static void _validateSet(double weightKg, int reps) {
    if (weightKg < 0 || weightKg > 1000) {
      throw ArgumentError('Weight must be between 0 and 1000 kg.');
    }
    if (reps < 1 || reps > 200) {
      throw ArgumentError('Reps must be between 1 and 200.');
    }
  }

  Future<String> addSet(
    String entryId,
    double weightKg,
    int reps, {
    bool isWarmup = false,
    int? restSeconds,
  }) async {
    _validateSet(weightKg, reps);
    final db = await _helper.database;
    return db.transaction((txn) async {
      final maxRow = await txn.rawQuery(
          'SELECT COALESCE(MAX(set_number), 0) AS m '
          'FROM workout_sets WHERE entry_id = ?',
          [entryId]);
      final n = (maxRow.first['m'] as int) + 1;
      final id = _uuid.v4();
      await txn.insert('workout_sets', {
        'id': id,
        'entry_id': entryId,
        'set_number': n,
        'weight_kg': weightKg,
        'reps': reps,
        'is_warmup': isWarmup ? 1 : 0,
        'rest_seconds': restSeconds,
      });
      return id;
    });
  }

  Future<void> updateSet(
      String setId, double weightKg, int reps, bool isWarmup) async {
    _validateSet(weightKg, reps);
    final db = await _helper.database;
    await db.update(
      'workout_sets',
      {'weight_kg': weightKg, 'reps': reps, 'is_warmup': isWarmup ? 1 : 0},
      where: 'id = ?',
      whereArgs: [setId],
    );
  }

  Future<void> deleteSet(String setId) async {
    final db = await _helper.database;
    await db.delete('workout_sets', where: 'id = ?', whereArgs: [setId]);
  }

  /// Most recent earlier, completed session containing this exact variation
  /// (warm-ups excluded). [before] is the start time of the current session.
  Future<PreviousPerformance?> previousPerformance(
      String variationId, DateTime before) async {
    final db = await _helper.database;
    final rows = await db.rawQuery('''
      SELECT e.id AS entry_id, s.started_at
      FROM workout_exercise_entries e
      JOIN workout_sessions s ON s.id = e.session_id
      WHERE e.variation_id = ?
        AND s.deleted_at IS NULL
        AND s.ended_at IS NOT NULL
        AND s.started_at < ?
      ORDER BY s.started_at DESC
      LIMIT 10
    ''', [variationId, _ts(before)]);
    for (final r in rows) {
      final setRows = await db.query('workout_sets',
          where: 'entry_id = ? AND is_warmup = 0',
          whereArgs: [r['entry_id']],
          orderBy: 'set_number ASC');
      if (setRows.isNotEmpty) {
        return PreviousPerformance(
          date: DateTime.parse(r['started_at'] as String).toLocal(),
          sets: setRows.map(_setFromRow).toList(),
        );
      }
    }
    return null;
  }

  /// Completed sessions containing this exact variation (working sets only),
  /// oldest first. Used for progress analysis.
  Future<List<VariationSession>> variationHistory(String variationId) async {
    final db = await _helper.database;
    final rows = await db.rawQuery('''
      SELECT e.id AS entry_id, s.started_at
      FROM workout_exercise_entries e
      JOIN workout_sessions s ON s.id = e.session_id
      WHERE e.variation_id = ?
        AND s.deleted_at IS NULL
        AND s.ended_at IS NOT NULL
      ORDER BY s.started_at ASC
    ''', [variationId]);
    final out = <VariationSession>[];
    for (final r in rows) {
      final setRows = await db.query('workout_sets',
          where: 'entry_id = ? AND is_warmup = 0',
          whereArgs: [r['entry_id']],
          orderBy: 'set_number ASC');
      if (setRows.isEmpty) continue;
      out.add(VariationSession(
        DateTime.parse(r['started_at'] as String).toLocal(),
        setRows
            .map((s) => SetEntry((s['weight_kg'] as num).toDouble(), s['reps'] as int))
            .toList(),
      ));
    }
    return out;
  }
}

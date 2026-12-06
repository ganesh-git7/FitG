import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/personal_record_model.dart';
import '../models/workout_model.dart';
import '../services/pr_service.dart';
import '../services/progressive_overload_service.dart';
import 'database_helper.dart';

/// Personal records are only ever APPENDED when a workout is finished.
/// If a completed workout is later edited or deleted, [rebuildAll] re-derives
/// them from the remaining history so they never point at data that no
/// longer exists.
class PrRepository {
  PrRepository(this._helper);

  final DatabaseHelper _helper;
  static const Uuid _uuid = Uuid();

  static String _ts(DateTime d) =>
      DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch, isUtc: true)
          .toIso8601String();

  static List<SetEntry> _working(WorkoutEntry e) =>
      e.workingSets.map((s) => SetEntry(s.weightKg, s.reps)).toList();

  Future<List<PrRecord>> _recordsFor(
      DatabaseExecutor db, String variationId) async {
    final rows = await db.query('personal_records',
        where: 'variation_id = ?', whereArgs: [variationId]);
    return rows
        .map((r) => PrRecord(
              variationId: variationId,
              type: prTypeFromDb(r['pr_type'] as String),
              value: (r['value'] as num).toDouble(),
              weightKg: (r['weight_kg'] as num?)?.toDouble(),
              reps: r['reps'] as int?,
              achievedAt: DateTime.parse(r['achieved_at'] as String).toLocal(),
              isBaseline: (r['is_baseline'] as int) == 1,
            ))
        .toList();
  }

  Future<void> _insert(DatabaseExecutor db, NewPr n) async {
    final r = n.record;
    await db.insert('personal_records', {
      'id': _uuid.v4(),
      'variation_id': r.variationId,
      'pr_type': prTypeToDb(r.type),
      'value': r.value,
      'weight_kg': r.weightKg,
      'reps': r.reps,
      'previous_value': n.previousValue,
      'is_baseline': r.isBaseline ? 1 : 0,
      'achieved_at': _ts(r.achievedAt),
      'created_at': _ts(DateTime.now()),
    });
  }

  /// Compares a just-finished workout with existing records and appends new
  /// ones. Returns everything found (baselines included).
  Future<List<PrAchievement>> recordForSession(WorkoutSession s) async {
    final db = await _helper.database;
    final out = <PrAchievement>[];
    await db.transaction((txn) async {
      for (final e in s.entries) {
        final working = _working(e);
        if (working.isEmpty) continue;
        final existing = await _recordsFor(txn, e.variation.id);
        final found = PrService.detect(
          variationId: e.variation.id,
          sets: working,
          existing: existing,
          achievedAt: s.startedAt,
        );
        for (final n in found) {
          await _insert(txn, n);
          out.add(PrAchievement(e.variation.name, n));
        }
      }
    });
    return out;
  }

  /// Replays all completed sessions (oldest first) to re-derive every record.
  Future<void> rebuildAll(List<WorkoutSession> completedOldestFirst) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.delete('personal_records');
      final memory = <String, List<PrRecord>>{};
      for (final s in completedOldestFirst) {
        for (final e in s.entries) {
          final working = _working(e);
          if (working.isEmpty) continue;
          final existing =
              memory.putIfAbsent(e.variation.id, () => <PrRecord>[]);
          final found = PrService.detect(
            variationId: e.variation.id,
            sets: working,
            existing: existing,
            achievedAt: s.startedAt,
          );
          for (final n in found) {
            await _insert(txn, n);
            existing.add(n.record);
          }
        }
      }
    });
  }

  Future<List<StoredPr>> _query(
      {String? where, List<Object?> args = const [], int? limit}) async {
    final db = await _helper.database;
    final whereSql = where == null ? '' : 'WHERE $where';
    final limitSql = limit == null ? '' : 'LIMIT $limit';
    final rows = await db.rawQuery('''
      SELECT p.id, p.variation_id, p.pr_type, p.value, p.weight_kg, p.reps,
             p.previous_value, p.is_baseline, p.achieved_at,
             v.name AS variation_name, x.name AS exercise_name,
             x.muscle_group
      FROM personal_records p
      JOIN exercise_variations v ON v.id = p.variation_id
      JOIN exercises x ON x.id = v.exercise_id
      $whereSql
      ORDER BY p.achieved_at DESC, p.created_at DESC
      $limitSql
    ''', args);
    return rows.map(StoredPr.fromRow).toList();
  }

  Future<List<StoredPr>> allStored() => _query();

  Future<List<StoredPr>> forVariation(String variationId) =>
      _query(where: 'p.variation_id = ?', args: [variationId]);

  /// Most recent beaten records (first-time baselines excluded).
  Future<List<StoredPr>> recent({int limit = 3}) =>
      _query(where: 'p.is_baseline = 0', limit: limit);
}

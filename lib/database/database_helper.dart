import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/user_model.dart';
import '../services/calorie_calculator.dart';
import 'migrations/migrations.dart';
import 'migrations/schema_v1.dart';

class DatabaseHelper {
  DatabaseHelper._(this._name);

  static final DatabaseHelper instance = DatabaseHelper._('fitg.db');

  /// In-memory database for tests (set `databaseFactory` first).
  factory DatabaseHelper.inMemory() => DatabaseHelper._(inMemoryDatabasePath);

  static const String profileId = 'me';
  static const Uuid _uuid = Uuid();

  final String _name;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
          final path = (_name == inMemoryDatabasePath || kIsWeb)
        ? _name
        : p.join(await getDatabasesPath(), _name);
    return openDatabase(
      path,
      version: DbMigrations.currentVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        final batch = db.batch();
        for (final sql in DbMigrations.createStatements) {
          batch.execute(sql);
        }
        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldV, newV) async {
        for (var v = oldV + 1; v <= newV; v++) {
          for (final sql in DbMigrations.upgrades[v] ?? const <String>[]) {
            await db.execute(sql);
          }
        }
      },
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  static String _now() => DateTime.now().toUtc().toIso8601String();

  // ---------------------------------------------------------------- profile

  Future<UserProfile?> getProfile() async {
    final db = await database;
    final rows =
        await db.query('user_profile', where: 'id = ?', whereArgs: [profileId]);
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }

  /// Saves the profile and ALWAYS appends a target_history row, so previously
  /// stored targets are never rewritten. (The profile row is updated in place,
  /// not REPLACEd, because replacing would cascade-delete target history.)
  Future<void> saveProfile(UserProfile profile, NutritionTargets t) async {
    final db = await database;
    final now = _now();
    await db.transaction((txn) async {
      final map = profile.toMap()..['updated_at'] = now;
      final updated = await txn.update('user_profile', map,
          where: 'id = ?', whereArgs: [profileId]);
      if (updated == 0) {
        await txn.insert('user_profile', {
          ...map,
          'id': profileId,
          'created_at': now,
        });
      }
      await txn.insert('target_history', {
        'id': _uuid.v4(),
        'profile_id': profileId,
        'effective_from': now,
        'weight_kg': profile.weightKg,
        'height_cm': profile.heightCm,
        'age': profile.age,
        'sex': profile.sex.name,
        'activity_level': profile.activityLevel.name,
        'goal': profile.goal.name,
        'bmr': t.bmr,
        'tdee': t.tdee,
        'calorie_target': t.calorieTarget,
        'protein_target_g': t.proteinTargetG,
        'created_at': now,
      });
    });
  }

  /// Oldest first.
  Future<List<TargetSnapshot>> getTargetHistory() async {
    final db = await database;
    final rows = await db.query('target_history', orderBy: 'effective_from ASC');
    return rows
        .map((r) => TargetSnapshot(
              effectiveFrom: DateTime.parse(r['effective_from'] as String),
              calorieTarget: r['calorie_target'] as int,
              proteinTargetG: r['protein_target_g'] as int,
              weightKg: (r['weight_kg'] as num).toDouble(),
            ))
        .toList();
  }

  // ------------------------------------------------------------ data delete

  Future<void> deleteAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in allTablesDeleteOrder) {
        await txn.delete(table);
      }
    });
  }
}

import 'package:uuid/uuid.dart';

import '../core/utilities/dates.dart';
import '../models/food_model.dart';
import '../models/nutrition_model.dart';
import 'database_helper.dart';

class FoodRepository {
  FoodRepository(this._helper);

  final DatabaseHelper _helper;
  static const Uuid _uuid = Uuid();

  static String _now() => DateTime.now().toUtc().toIso8601String();

  Map<String, Object?> _entryMap(FoodEntry e) => {
        'id': e.id,
        'logged_date': toDateKey(e.loggedAt),
        'logged_at': e.loggedAt.toUtc().toIso8601String(),
        'meal': e.meal.db,
        'name': e.name,
        'weight_g': e.weightG,
        'calories': e.macros.calories,
        'protein_g': e.macros.protein,
        'carbs_g': e.macros.carbs,
        'fat_g': e.macros.fat,
        'source': e.source.db,
        'confidence': e.confidence,
        'image_path': e.imagePath,
      };

  // ------------------------------------------------------------ food entries

  Future<void> insertEntry(FoodEntry e) async {
    final db = await _helper.database;
    final now = _now();
    // Same id twice throws (primary key) -> no accidental duplicates.
    await db.insert('food_entries', {
      ..._entryMap(e),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> updateEntry(FoodEntry e) async {
    final db = await _helper.database;
    final map = _entryMap(e)
      ..remove('id')
      ..['updated_at'] = _now();
    final n = await db.update('food_entries', map,
        where: 'id = ? AND deleted_at IS NULL', whereArgs: [e.id]);
    if (n == 0) throw StateError('Food entry not found: ${e.id}');
  }

  Future<void> softDeleteEntry(String id) async {
    final db = await _helper.database;
    await db.update(
      'food_entries',
      {'deleted_at': _now(), 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> restoreEntry(String id) async {
    final db = await _helper.database;
    await db.update(
      'food_entries',
      {'deleted_at': null, 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<FoodEntry>> entriesForDate(String dateKey) async {
    final db = await _helper.database;
    final rows = await db.query(
      'food_entries',
      where: 'logged_date = ? AND deleted_at IS NULL',
      whereArgs: [dateKey],
      orderBy: 'logged_at ASC',
    );
    return rows.map(FoodEntry.fromMap).toList();
  }

  Future<Macros> totalsForDate(String dateKey) async {
    final entries = await entriesForDate(dateKey);
    return entries.fold<Macros>(Macros.zero, (s, e) => s + e.macros);
  }

  // --------------------------------------------------------- nutrition cache

  Map<String, Object?> _foodValues(FoodItem f, String now) => {
        'name': f.name,
        'calories_per_100g': f.per100g.calories,
        'protein_per_100g': f.per100g.protein,
        'carbs_per_100g': f.per100g.carbs,
        'fat_per_100g': f.per100g.fat,
        'fetched_at': now,
      };

  /// Inserts or updates bundled foods (update-then-insert, so existing rows
  /// keep their ids and anything referencing them).
  Future<void> seedBundled(List<FoodItem> items) async {
    final db = await _helper.database;
    final now = _now();
    await db.transaction((txn) async {
      for (final f in items) {
        final values = _foodValues(f, now);
        final n = await txn.update('nutrition_cache', values,
            where: 'source = ? AND source_food_id = ?',
            whereArgs: [f.source, f.sourceFoodId]);
        if (n == 0) {
          await txn.insert('nutrition_cache', {
            'id': f.id,
            'source': f.source,
            'source_food_id': f.sourceFoodId,
            ...values,
          });
        }
      }
    });
  }

  static String _escapeLike(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  /// All words must match (any order). Custom foods are listed first.
  Future<List<FoodItem>> searchFoods(String query, {int limit = 60}) async {
    final db = await _helper.database;
    final words = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final where = <String>[];
    final args = <Object?>[];
    for (final w in words) {
      where.add("name LIKE ? ESCAPE '\\'");
      args.add('%${_escapeLike(w)}%');
    }
    final rows = await db.query(
      'nutrition_cache',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: "CASE source WHEN 'custom' THEN 0 ELSE 1 END, name COLLATE NOCASE",
      limit: limit,
    );
    return rows.map(FoodItem.fromMap).toList();
  }

  Future<FoodItem> saveCustomFood(String name, Macros per100g) async {
    final db = await _helper.database;
    final id = _uuid.v4();
    final item = FoodItem(
      id: id,
      source: 'custom',
      sourceFoodId: id,
      name: name,
      per100g: per100g,
    );
    await db.insert('nutrition_cache', {
      'id': id,
      'source': 'custom',
      'source_food_id': id,
      ..._foodValues(item, _now()),
    });
    return item;
  }

  Future<void> deleteCustomFood(String id) async {
    final db = await _helper.database;
    await db.delete('nutrition_cache',
        where: "id = ? AND source = 'custom'", whereArgs: [id]);
  }
}

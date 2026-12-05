// Needs native SQLite on the host (same as database_test.dart).
import 'package:fitg/database/database_helper.dart';
import 'package:fitg/database/food_repository.dart';
import 'package:fitg/models/food_model.dart';
import 'package:fitg/models/nutrition_model.dart';
import 'package:fitg/services/bundled_foods.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

FoodEntry entry(String id, DateTime when, {double kcal = 200, double p = 10}) =>
    FoodEntry(
      id: id,
      loggedAt: when,
      meal: MealType.lunch,
      name: 'Test food',
      weightG: 100,
      macros: Macros(calories: kcal, protein: p, carbs: 20, fat: 5),
      source: FoodSource.manual,
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;
  late FoodRepository repo;
  setUp(() {
    db = DatabaseHelper.inMemory();
    repo = FoodRepository(db);
  });
  tearDown(() => db.close());

  final day = DateTime(2026, 3, 5, 13, 30);

  test('insert, read, totals', () async {
    await repo.insertEntry(entry('a', day, kcal: 200, p: 10));
    await repo.insertEntry(entry('b', day, kcal: 300, p: 20));
    final list = await repo.entriesForDate('2026-03-05');
    expect(list.length, 2);
    final t = await repo.totalsForDate('2026-03-05');
    expect(t.calories, 500);
    expect(t.protein, 30);
  });

  test('entries are separated by date', () async {
    await repo.insertEntry(entry('a', day));
    await repo.insertEntry(entry('b', day.add(const Duration(days: 1))));
    expect((await repo.entriesForDate('2026-03-05')).length, 1);
    expect((await repo.entriesForDate('2026-03-06')).length, 1);
  });

  test('duplicate id is rejected', () async {
    await repo.insertEntry(entry('a', day));
    expect(() => repo.insertEntry(entry('a', day)), throwsA(isA<Exception>()));
  });

  test('update, soft delete, restore', () async {
    await repo.insertEntry(entry('a', day, kcal: 200));
    await repo.updateEntry(entry('a', day, kcal: 250));
    expect((await repo.totalsForDate('2026-03-05')).calories, 250);

    await repo.softDeleteEntry('a');
    expect(await repo.entriesForDate('2026-03-05'), isEmpty);
    await repo.restoreEntry('a');
    expect((await repo.entriesForDate('2026-03-05')).length, 1);
  });

  test('updating a missing entry throws', () async {
    expect(() => repo.updateEntry(entry('nope', day)), throwsStateError);
  });

  test('seed is idempotent and searchable', () async {
    await repo.seedBundled(bundledFoods);
    await repo.seedBundled(bundledFoods);
    final all = await repo.searchFoods('');
    expect(all.length, bundledFoods.length);

    final rice = await repo.searchFoods('rice');
    expect(rice, isNotEmpty);
    expect(rice.every((f) => f.name.toLowerCase().contains('rice')), isTrue);

    final multi = await repo.searchFoods('chicken rice');
    expect(multi.any((f) => f.name.startsWith('Chicken rice')), isTrue);

    expect(await repo.searchFoods('zzzzqqq'), isEmpty);
    expect(await repo.searchFoods('100%'), isEmpty); // % is not a wildcard
  });

  test('custom foods list first and can be deleted', () async {
    await repo.seedBundled(bundledFoods);
    final c = await repo.saveCustomFood(
        'Rice special', const Macros(calories: 100, protein: 5, carbs: 10, fat: 2));
    final r = await repo.searchFoods('rice');
    expect(r.first.id, c.id);
    expect(r.first.isCustom, isTrue);

    await repo.deleteCustomFood(c.id);
    expect((await repo.searchFoods('Rice special')), isEmpty);
    // Bundled foods cannot be deleted through this path.
    await repo.deleteCustomFood('bundled_white_rice');
    expect((await repo.searchFoods('white rice')), isNotEmpty);
  });
}

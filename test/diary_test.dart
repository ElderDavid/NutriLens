import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nutrilens_ai/data/local/app_database.dart';
import 'package:nutrilens_ai/data/local/caribbean_catalog.dart';
import 'package:nutrilens_ai/data/remote/photo_estimator.dart';
import 'package:nutrilens_ai/domain/food/meal.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('legacy diary migrates once; date, ranges and favorite survive edits',
      () async {
    final tmp = await Directory.systemTemp.createTemp('nutrilens-diary-');
    addTearDown(() => tmp.delete(recursive: true));
    final path = '${tmp.path}/v1.sqlite';
    final old = await openDatabase(path, version: 1, onCreate: (db, _) async {
      await db.execute(
          'CREATE TABLE diary_entries(id INTEGER PRIMARY KEY, label TEXT, grams REAL,kcal REAL,logged_at TEXT)');
      await db.insert('diary_entries', {
        'label': 'Arepa',
        'grams': 70,
        'kcal': 135,
        'logged_at': '2026-12-01T23:59:00'
      });
    });
    await old.close();
    final db = AppDatabase(pathOverride: path);
    await db.open();
    final today = DateTime(2026, 12, 2), before = DateTime(2026, 12, 1);
    expect((await db.entries(before)).single.meal.calories, '135 kcal');
    expect(await db.entries(today), isEmpty);
    final meal = everydayMeals['Almuerzo']!.first;
    await db.saveMeal(meal, today, 'Almuerzo', remember: true);
    var rows = await db.entries(today);
    expect(rows.single.meal.parts.length, 3);
    final id = rows.single.id;
    final edited = Meal('Mi plato', [meal.parts.first.scaled(2)]);
    await db.saveMeal(edited, today, 'Cena', id: id);
    await db.db.close();
    await db.open();
    rows = await db.entries(today);
    expect(rows.single.category, 'Cena');
    expect(rows.single.meal.high, edited.high);
    expect((await db.templates()).single.low, meal.low);
    await db.deleteMeal(id);
    expect(await db.entries(today), isEmpty);
    expect((await db.entries(before)).length, 1);
    await db.db.close();
  });
  test('real and absent food contracts; invalid ranges and mocks rejected', () {
    final payload = {
      'estimate_kind': 'estimate',
      'provider': 'groq',
      'items': [
        {
          'name': 'Prueba',
          'grams_low': 50,
          'grams_high': 100,
          'kcal_low': 30,
          'kcal_high': 90
        }
      ]
    };
    final p = parsePhotoEstimate(payload).single;
    expect(p.scaled(2).kcalHigh, 180);
    expect(p.atGrams(150).kcalLow, 60);
    expect(parsePhotoEstimate({...payload, 'items': []}), isEmpty);
    expect(() => parsePhotoEstimate({...payload, 'provider': 'mock'}),
        throwsFormatException);
    expect(
        () => parsePhotoEstimate({
              ...payload,
              'items': [
                {'name': 'Prueba', 'grams_low': 200, 'grams_high': 100}
              ]
            }),
        throwsFormatException);
  });
  test('catalog covers four occasions and economical plates are usable offline',
      () {
    final meals = everydayMeals.values.expand((e) => e);
    expect(everydayMeals.keys, containsAll(mealTimes));
    expect(meals.map((m) => m.title), containsAll(budgetMeals));
    for (final p in ingredients.values) {
      expect(p.grams, greaterThan(0));
      expect(p.kcalHigh, greaterThanOrEqualTo(p.kcalLow));
    }
  });
}

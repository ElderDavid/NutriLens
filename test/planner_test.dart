import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nutrilens_ai/data/local/app_database.dart';
import 'package:nutrilens_ai/data/local/caribbean_catalog.dart';
import 'package:nutrilens_ai/domain/food/meal.dart';
import 'package:nutrilens_ai/features/planner/voice_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await loadCatalog();
  });
  late AppDatabase db;
  late Directory dir;
  final day = DateTime(2026, 12, 9);
  late Recipe pot;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('planner-test');
    db = AppDatabase(pathOverride: '${dir.path}/test.sqlite');
    await db.open();
    pot = Recipe(
        Meal('Arroz de casa', [
          ingredients['arroz']!.atGrams(400),
          ingredients['queso']!.atGrams(80)
        ]),
        4,
        'Mezclar');
  });
  tearDown(() async {
    await db.db.close();
    await dir.delete(recursive: true);
  });
  test('v2 upgrades with existing food and independently editable recipes',
      () async {
    await db.saveMeal(pot.forServings(1), day, 'Almuerzo', remember: true);
    for (final table in ['shopping', 'recipes', 'habits', 'photo_trials']) {
      await db.db.execute('DROP TABLE $table');
    }
    await db.db.setVersion(2);
    await db.db.close();
    await db.open();
    expect((await db.entries(day)).single.meal.calories,
        pot.forServings(1).calories);
    await db.saveRecipe(pot);
    final saved = (await db.recipes()).single;
    expect(saved.forServings(2).low, closeTo(pot.meal.low / 2, .001));
    await db.buyRecipe(saved, 2);
    await db.buyRecipe(saved, 1);
    final rows = await db.shopping();
    expect(rows.map((r) => r['quantity']), [300, 60]);
    await db.db.update('shopping', {'checked': 1},
        where: 'name=?', whereArgs: [ingredients['queso']!.name]);
    await db.buyRecipe(saved, 1);
    expect((await db.shopping()).length, 3);
  });
  test(
      'sleep totals replace by day; optional event history observes week boundary',
      () async {
    await db.saveHabit('Sueño', day, 6, '');
    await db.saveHabit('Sueño', day, 7.5, '');
    await db.saveHabit('Actividad', day, 35, 'Caminata');
    await db.saveHabit('Antojo', DateTime(2026, 12, 2), 3, '');
    final rows = await db.habits(day);
    expect(rows.length, 2);
    expect(rows.singleWhere((r) => r['kind'] == 'Sueño')['amount'], 7.5);
  });
  test('snapshot roundtrip and atomic rejection of damaged data', () async {
    await db.saveRecipe(pot);
    await db.buyRecipe(pot, 1);
    await db.addWeight(80);
    await db.saveHabit('Antojo', day, 3, 'Tarde');
    await db.saveMeal(pot.forServings(1), day, 'Cena', remember: true);
    final saved = await db.snapshot();
    await db.clearPersonalData();
    expect(await db.recipes(), isEmpty);
    await db.restoreSnapshot(saved);
    expect(await db.snapshot(), saved);
    final bad = jsonDecode(saved);
    bad['tables']['habits'][0]['amount'] = 99;
    await expectLater(
        db.restoreSnapshot(jsonEncode(bad)), throwsFormatException);
    expect(await db.snapshot(), saved);
  });
  test('voice suggests local foods and cannot auto-save unknown words', () {
    expect(voiceMatches('comí arroz de fideos con queso').map((m) => m.title),
        contains('Arroz de fideos con queso y platanito'));
    expect(voiceMatches('xyz'), isEmpty);
  });
}

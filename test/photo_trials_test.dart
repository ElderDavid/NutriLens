import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:nutrilens_ai/core/planner_channel.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nutrilens_ai/data/local/app_database.dart';
import 'package:nutrilens_ai/data/remote/photo_estimator.dart';
import 'package:nutrilens_ai/domain/food/meal.dart';
import 'package:nutrilens_ai/domain/food/weighed_item.dart';
import 'package:nutrilens_ai/features/diary/photo_trials.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeEstimator implements PhotoEstimator {
  int calls = 0;
  @override
  Future<List<Portion>> estimate(File image) async {
    calls++;
    return [const Portion('Arroz', 75, 125, 90, 180, 'test')];
  }
}

class RecordingTrialDatabase extends AppDatabase {
  final rows = <DataRowMap>[];
  @override
  Future<List<DataRowMap>> trials() async => List.of(rows);
  @override
  Future<void> saveTrial(String title, List<WeighedItem> items) async {
    rows.add({
      'title': title,
      'id': 1,
      'measured_at': '2026-12-10T10:00:00',
      'comparisons': jsonEncode(items.map((e) => e.toJson()).toList())
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('es_CO');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('signed errors, inclusive ranges and omitted or extra detections', () {
    final over = WeighedItem('A', 50, low: 50, high: 70);
    expect(over.difference, 10);
    expect(over.covered, isTrue);
    final under = WeighedItem('A', 75, low: 50, high: 70);
    expect(under.difference, -15);
    expect(under.covered, isFalse);
    expect(WeighedItem('A', 0, low: 50, high: 70).absent, isTrue);
    expect(WeighedItem('B', 60).midpoint, isNull);
    expect(() => WeighedItem('B', 0), throwsFormatException);
  });

  test(
      'migrates v3, restores either backup version and isolates diary and tests',
      () async {
    final dir = await Directory.systemTemp.createTemp('weighed-plate');
    final db = AppDatabase(pathOverride: '${dir.path}/db.sqlite');
    await db.open();
    addTearDown(() async {
      await db.db.close();
      await dir.delete(recursive: true);
    });
    final legacy = jsonDecode(await db.snapshot());
    legacy['format'] = 'nutrilens/1';
    legacy['tables'].remove('photo_trials');
    await db.db.execute('DROP TABLE photo_trials');
    await db.db.setVersion(3);
    await db.db.close();
    await db.open();
    await db.saveTrial('Almuerzo', [
      WeighedItem('Queso', 32, low: 25, high: 35),
      WeighedItem('Bollo', 60)
    ]);
    final snapshot = await db.snapshot();
    expect(await db.entries(DateTime.now()), isEmpty);
    await db.clearPersonalData();
    expect(await db.trials(), isEmpty);
    await db.restoreSnapshot(snapshot);
    final items = AppDatabase.trialItems((await db.trials()).single);
    expect(items.first.difference, -2);
    expect(items.last.missed, isTrue);
    await db.restoreSnapshot(jsonEncode(legacy));
    expect(await db.trials(), isEmpty);
  });
  testWidgets('share and save an agreed UTF-8 report for saved trials only',
      (t) async {
    final db = RecordingTrialDatabase();
    await db.saveTrial('Arroz & plátano', [
      WeighedItem('Queso', 32.5, low: 20, high: 30),
      WeighedItem('Tajadas', 50),
      WeighedItem('Guineo', 0, low: 40, high: 60)
    ]);
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(plannerChannel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(plannerChannel, null));
    await t.pumpWidget(MaterialApp(home: PhotoTrials(db)));
    await t.pumpAndSettle();
    final export = find.text('Exportar pruebas');
    await t.ensureVisible(export);
    await t.tap(export);
    await t.pumpAndSettle();
    expect(calls, isEmpty);
    await t.tap(find.text('Compartir archivo'));
    await t.pumpAndSettle();
    expect(calls.single.method, 'shareTrials');
    final report = jsonDecode(calls.single.arguments['report'] as String);
    expect(report.keys, unorderedEquals(['format', 'trials']));
    expect(report['format'], 'nutrilens.weighed-trials/1');
    final trial = report['trials'].single;
    expect(trial['dish'], 'Arroz & plátano');
    expect(trial['date'], '2026-12-10');
    expect(trial['foods'][0]['ai_minus_measured_g'], -7.5);
    expect(trial['foods'][0]['within_range'], false);
    expect(trial['foods'][1]['status'], 'missed');
    expect(trial['foods'][1]['ai_low_g'], isNull);
    expect(trial['foods'][2]['status'], 'extra');
    expect(trial['foods'][2]['measured_g'], 0);
    await t.tap(export);
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar archivo'));
    await t.pumpAndSettle();
    expect(calls.last.method, 'saveTrials');
    expect(calls.last.arguments, calls.first.arguments);
  });

  testWidgets('photo then measured grams, result and original range in history',
      (t) async {
    final db = RecordingTrialDatabase(), estimator = FakeEstimator();
    ImageSource? source;
    await t.pumpWidget(MaterialApp(
        home: PhotoTrials(db, estimator: estimator, pick: (s) async {
      source = s;
      return File('assets/arroz_fideos.webp');
    })));
    await t.tap(find.text('Galería'));
    await t.pumpAndSettle();
    expect(source, ImageSource.gallery);
    final save = find.text('Guardar y comparar');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(db.rows, isEmpty);
    final grams = find.byType(TextFormField).last;
    await t.ensureVisible(grams);
    await t.enterText(grams, '130,5');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(estimator.calls, 1);
    final saved = AppDatabase.trialItems(db.rows.single).single;
    expect(saved.difference, -30.5);
    expect(saved.low, 75);
    expect(saved.high, 125);
    expect(find.textContaining('30.5 g de menos'), findsOneWidget);
    expect(find.textContaining('fuera del rango'), findsOneWidget);
  });
}

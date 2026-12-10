import 'dart:convert';
import '../../domain/food/meal.dart';
import '../../domain/food/weighed_item.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

part 'planner_store.dart';

class AppDatabase {
  AppDatabase({String? pathOverride}) : _pathOverride = pathOverride;

  final String? _pathOverride;
  Database? _db;
  Database get db => _db!;

  Future<void> open() async {
    final path = _pathOverride ??
        p.join((await getApplicationDocumentsDirectory()).path,
            'nutrilens.sqlite');
    _db = await openDatabase(path, version: 4,
        onUpgrade: (db, old, version) async {
      if (old < 2) await _createDiary(db);
      if (old < 3) await _createPlanner(db);
      if (old < 4) await _createTrials(db);
    }, onCreate: (database, version) async {
      await database.execute('''CREATE TABLE profile (
          id INTEGER PRIMARY KEY CHECK(id = 1), age INTEGER, height_cm REAL,
          weight_kg REAL, formula_sex TEXT, activity TEXT NOT NULL DEFAULT 'sedentary',
          goal_low INTEGER, goal_high INTEGER, goal_kcal INTEGER, updated_at TEXT NOT NULL)''');
      await database.execute('''CREATE TABLE foods (
          id INTEGER PRIMARY KEY AUTOINCREMENT, barcode TEXT UNIQUE, name TEXT NOT NULL,
          brand TEXT, kcal_100g REAL NOT NULL, protein_100g REAL NOT NULL,
          carbs_100g REAL NOT NULL, fat_100g REAL NOT NULL, source TEXT NOT NULL)''');
      await database.execute('''CREATE TABLE diary_entries (
          id INTEGER PRIMARY KEY AUTOINCREMENT, food_id INTEGER, label TEXT NOT NULL,
          grams REAL NOT NULL, kcal REAL NOT NULL, logged_at TEXT NOT NULL,
          FOREIGN KEY(food_id) REFERENCES foods(id))''');
      await database.execute('''CREATE TABLE weights (
          id INTEGER PRIMARY KEY AUTOINCREMENT, kg REAL NOT NULL,
          measured_at TEXT NOT NULL, note TEXT)''');
      await _createDiary(database);
      await _createPlanner(database);
      await _createTrials(database);
    });
  }

  static Future<void> _createTrials(Database db) =>
      db.execute('''CREATE TABLE photo_trials (
    id INTEGER PRIMARY KEY, title TEXT NOT NULL, measured_at TEXT NOT NULL, comparisons TEXT NOT NULL)''');

  Future<void> saveTrial(String title, List<WeighedItem> items) async {
    if (items.isEmpty) throw const FormatException('Añade un alimento');
    await db.insert('photo_trials', {
      'title': title,
      'measured_at': DateTime.now().toIso8601String(),
      'comparisons': jsonEncode(items.map((item) => item.toJson()).toList())
    });
  }

  Future<List<DataRowMap>> trials() =>
      db.query('photo_trials', orderBy: 'id DESC');

  static List<WeighedItem> trialItems(DataRowMap row) {
    final items = (jsonDecode(row['comparisons'] as String) as List)
        .map((item) => WeighedItem.fromJson(item as Map<String, dynamic>))
        .toList();
    if (items.isEmpty) throw const FormatException('Prueba sin alimentos');
    return items;
  }

  Future<List<Map<String, Object?>>> foods(String query) => db.query('foods',
      where: 'name LIKE ? OR brand LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'name',
      limit: 50);

  Future<void> cacheFood(Map<String, Object?> food) async {
    await db.insert('foods', food,
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> _createDiary(Database db) async {
    await db.execute('''CREATE TABLE meals (
      id INTEGER PRIMARY KEY, title TEXT NOT NULL, category TEXT NOT NULL,
      logged_at TEXT NOT NULL, parts TEXT NOT NULL)''');
    await db.execute('CREATE INDEX meals_by_date ON meals(logged_at)');
    await db.execute('''CREATE TABLE templates (
      title TEXT PRIMARY KEY COLLATE NOCASE, parts TEXT NOT NULL)''');
    for (final row in await db.query('diary_entries')) {
      final label = row['label'] as String;
      final grams = (row['grams'] as num).toDouble();
      final kcal = (row['kcal'] as num).toDouble();
      await db.insert('meals', {
        'id': row['id'],
        'title': label,
        'category': 'Sin clasificar',
        'logged_at': row['logged_at'],
        'parts': _encode(
            [Portion(label, grams, grams, kcal, kcal, 'Registro anterior')])
      });
    }
  }

  static String _encode(List<Portion> parts) =>
      jsonEncode(parts.map((p) => p.toJson()).toList());
  static Meal _decode(Map<String, Object?> row) => Meal(
      row['title'] as String,
      (jsonDecode(row['parts'] as String) as List)
          .map((p) => Portion.fromJson(p as Map<String, dynamic>))
          .toList());

  Future<List<DiaryMeal>> entries(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final rows = await db.query('meals',
        where: 'logged_at >= ? AND logged_at < ?',
        whereArgs: [
          start.toIso8601String().substring(0, 10),
          end.toIso8601String().substring(0, 10)
        ],
        orderBy: 'logged_at, id');
    return rows
        .map((r) => DiaryMeal(
            r['id'] as int,
            DateTime.parse(r['logged_at'] as String),
            r['category'] as String,
            _decode(r)))
        .toList();
  }

  Future<void> saveMeal(Meal meal, DateTime time, String category,
          {int? id, bool remember = false}) =>
      db.transaction((txn) async {
        final parts = _encode(meal.parts);
        final row = {
          'title': meal.title,
          'parts': parts,
          'category': category,
          'logged_at': time.toIso8601String()
        };
        if (id == null) {
          await txn.insert('meals', row);
        } else {
          await txn.update('meals', row, where: 'id = ?', whereArgs: [id]);
        }
        if (remember) {
          await txn.insert('templates', {'title': meal.title, 'parts': parts},
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

  Future<void> deleteMeal(int id) async {
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Meal>> templates() async =>
      (await db.query('templates', orderBy: 'title COLLATE NOCASE'))
          .map(_decode)
          .toList();

  Future<Map<String, Object?>?> readProfile() async {
    final rows = await db.query('profile', where: 'id = 1');
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> saveProfile(Map<String, Object?> profile) async {
    await db.insert('profile',
        {...profile, 'id': 1, 'updated_at': DateTime.now().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> addWeight(double kg) async {
    await db.insert('weights', {
      'kg': kg,
      'measured_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> recentWeights() =>
      db.query('weights', orderBy: 'measured_at DESC', limit: 30);
}

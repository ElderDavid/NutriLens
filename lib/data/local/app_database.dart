import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({String? pathOverride}) : _pathOverride = pathOverride;

  final String? _pathOverride;
  Database? _db;
  Database get db => _db!;

  Future<void> open() async {
    final path = _pathOverride ?? p.join(
      (await getApplicationDocumentsDirectory()).path, 'nutrilens.sqlite');
    _db = await openDatabase(path,
      version: 1,
      onCreate: (database, version) async {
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
      });
  }

  Future<List<Map<String, Object?>>> foods(String query) => db.query('foods',
    where: 'name LIKE ? OR brand LIKE ?', whereArgs: ['%$query%', '%$query%'],
    orderBy: 'name', limit: 50);

  Future<void> cacheFood(Map<String, Object?> food) async {
    await db.insert('foods', food, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> todayEntries() => db.query('diary_entries',
    where: 'logged_at >= ?',
    whereArgs: [DateTime.now().toIso8601String().substring(0, 10)],
    orderBy: 'logged_at DESC');

  Future<void> addEntry({required String label, required double grams,
    required double calories, int? foodId}) async {
    await db.insert('diary_entries', {
      'food_id': foodId, 'label': label, 'grams': grams, 'kcal': calories,
      'logged_at': DateTime.now().toIso8601String(),
    });
  }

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
      'kg': kg, 'measured_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> recentWeights() => db.query('weights',
    orderBy: 'measured_at DESC', limit: 30);
}

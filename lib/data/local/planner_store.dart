part of 'app_database.dart';

Future<void> _createPlanner(Database db) async {
  await db.execute('''CREATE TABLE recipes(id INTEGER PRIMARY KEY,
    title TEXT NOT NULL, servings INTEGER NOT NULL CHECK(servings BETWEEN 1 AND 100),
    parts TEXT NOT NULL, instructions TEXT NOT NULL)''');
  await db.execute('''CREATE TABLE shopping(id INTEGER PRIMARY KEY,
    name TEXT COLLATE NOCASE NOT NULL, quantity REAL NOT NULL CHECK(quantity>0),
    unit TEXT NOT NULL, checked INTEGER NOT NULL DEFAULT 0 CHECK(checked IN (0,1)))''');
  await db.execute('''CREATE TABLE habits(id INTEGER PRIMARY KEY,
    kind TEXT NOT NULL CHECK(kind IN ('Antojo','Sueño','Actividad')),
    day TEXT NOT NULL, amount REAL NOT NULL, note TEXT NOT NULL)''');
  await db.execute(
      "CREATE UNIQUE INDEX sleep_by_day ON habits(day) WHERE kind='Sueño'");
}

typedef DataRowMap = Map<String, Object?>;

class Recipe {
  const Recipe(this.meal, this.servings, this.instructions, {this.id});
  final Meal meal;
  final int servings;
  final String instructions;
  final int? id;
  Meal forServings(double count) => Meal(
      meal.title, [for (final p in meal.parts) p.scaled(count / servings)]);
}

const _backupTables = [
  'profile',
  'weights',
  'meals',
  'templates',
  'recipes',
  'shopping',
  'habits',
  'photo_trials'
];
String plannerDay(DateTime day) => day.toIso8601String().substring(0, 10);

extension PlannerStore on AppDatabase {
  Future<List<Recipe>> recipes() async => [
        for (final row
            in await db.query('recipes', orderBy: 'title COLLATE NOCASE'))
          Recipe(AppDatabase._decode(row), row['servings'] as int,
              row['instructions'] as String,
              id: row['id'] as int)
      ];
  Future<void> saveRecipe(Recipe recipe) async {
    final row = {
      'title': recipe.meal.title,
      'parts': AppDatabase._encode(recipe.meal.parts),
      'servings': recipe.servings,
      'instructions': recipe.instructions
    };
    if (recipe.id == null) {
      await db.insert('recipes', row);
    } else {
      await db.update('recipes', row, where: 'id=?', whereArgs: [recipe.id]);
    }
  }

  Future<void> buyRecipe(Recipe recipe, double servings) =>
      db.transaction((txn) async {
        for (final p in recipe.forServings(servings).parts) {
          final changed = await txn.rawUpdate(
              'UPDATE shopping SET quantity=quantity+? WHERE id=(SELECT id FROM shopping WHERE name=? AND unit=? AND checked=0 ORDER BY id LIMIT 1)',
              [p.grams, p.name, 'g']);
          if (changed == 0) {
            await txn.insert(
                'shopping', {'name': p.name, 'quantity': p.grams, 'unit': 'g'});
          }
        }
      });
  Future<List<DataRowMap>> shopping() =>
      db.query('shopping', orderBy: 'checked, name COLLATE NOCASE');
  Future<List<DataRowMap>> habits(DateTime end) => db.query('habits',
      where: 'day BETWEEN ? AND ?',
      whereArgs: [
        plannerDay(DateTime(end.year, end.month, end.day - 6)),
        plannerDay(end)
      ],
      orderBy: 'day DESC,id DESC');
  Future<void> saveHabit(String kind, DateTime day, double value, String note,
          {int? id}) =>
      db.transaction((txn) async {
        final row = {
          'kind': kind,
          'day': plannerDay(day),
          'amount': value,
          'note': note
        };
        if (id != null) {
          await txn.update('habits', row, where: 'id=?', whereArgs: [id]);
          return;
        }
        if (kind == 'Sueño') {
          final changed = await txn.update('habits', row,
              where: 'kind=? AND day=?', whereArgs: [kind, plannerDay(day)]);
          if (changed > 0) return;
        }
        await txn.insert('habits', row);
      });
  Future<String> snapshot() => db.transaction((txn) async => jsonEncode({
        'format': 'nutrilens/2',
        'tables': {for (final t in _backupTables) t: await txn.query(t)}
      }));
  Future<void> clearPersonalData() => db.transaction((txn) async {
        for (final t in [..._backupTables, 'diary_entries', 'foods']) {
          await txn.delete(t);
        }
      });
  Future<void> restoreSnapshot(String snapshot) async {
    final data = jsonDecode(snapshot);
    void check(bool valid) {
      if (!valid) throw const FormatException('Copia incompatible o dañada');
    }

    check(data is Map &&
        ['nutrilens/1', 'nutrilens/2'].contains(data['format']) &&
        data['tables'] is Map);
    final tables = Map.of(data['tables'] as Map);
    if (data['format'] == 'nutrilens/1') {
      check(!tables.containsKey('photo_trials'));
      tables['photo_trials'] = [];
    }
    check(tables.length == _backupTables.length);
    await db.transaction((txn) async {
      for (final t in _backupTables) {
        final rows = tables[t];
        check(rows is List);
        final schema = await txn.rawQuery('PRAGMA table_info($t)');
        await txn.delete(t);
        for (final data in rows) {
          check(data is Map<String, dynamic>);
          final row = data as Map<String, dynamic>;
          check(row.length == schema.length);
          for (final col in schema) {
            final name = col['name'] as String;
            check(row.containsKey(name));
            final v = row[name];
            if (v == null) {
              check(col['notnull'] == 0 && col['pk'] == 0);
              continue;
            }
            switch (col['type']) {
              case 'TEXT':
                check(v is String);
              case 'INTEGER':
                check(v is int);
              case 'REAL':
                check(v is num && v.isFinite);
            }
          }
          if (t == 'photo_trials') AppDatabase.trialItems(row);
          if (row.containsKey('parts')) {
            final meal = AppDatabase._decode(row);
            check(meal.parts.isNotEmpty &&
                meal.parts.every((p) =>
                    p.name.isNotEmpty &&
                    p.gramsLow >= 0 &&
                    p.gramsHigh >= p.gramsLow &&
                    p.grams > 0 &&
                    p.kcalLow >= 0 &&
                    p.kcalHigh >= p.kcalLow &&
                    [p.gramsLow, p.gramsHigh, p.kcalLow, p.kcalHigh]
                        .every((n) => n.isFinite)));
          }
          for (final field in [
            'day',
            'updated_at',
            'logged_at',
            'measured_at'
          ]) {
            if (row.containsKey(field)) {
              check(DateTime.tryParse(row[field] as String) != null);
            }
          }
          if (t == 'profile') {
            check(['sedentary', 'light', 'moderate', 'high']
                .contains(row['activity']));
            check([null, 'female', 'male'].contains(row['formula_sex']));
          }
          if (t == 'habits') {
            final amount = row['amount'] as num;
            check(switch (row['kind']) {
              'Antojo' => amount >= 1 && amount <= 5,
              'Sueño' => amount >= 0 && amount <= 24,
              'Actividad' => amount > 0 && amount <= 1440,
              _ => false
            });
          }
          await txn.insert(t, row);
        }
      }
      await txn.delete('diary_entries');
      await txn.delete('foods');
    });
  }
}

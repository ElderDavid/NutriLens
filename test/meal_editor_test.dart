import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:nutrilens_ai/data/local/app_database.dart';
import 'package:nutrilens_ai/domain/food/meal.dart';
import 'package:nutrilens_ai/features/diary/meal_editor.dart';

class RecordingDatabase extends AppDatabase {
  Meal? saved;
  bool remembered = false;
  @override
  Future<void> saveMeal(Meal meal, DateTime time, String category,
      {int? id, bool remember = false}) async {
    saved = meal;
    remembered = remember;
  }

  @override
  Future<List<Meal>> templates() async => [];
}

void main() {
  testWidgets('search a local dish, adjust a portion and save all ingredients',
      (tester) async {
    final db = RecordingDatabase();
    await tester
        .pumpWidget(MaterialApp(home: MealEditor(db, DateTime(2026, 12, 1))));
    await tester.tap(find.text('Añadir plato o ingrediente'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'arroz de fideos con queso');
    await tester.pumpAndSettle();
    final dish = find.text('Arroz de fideos con queso y platanito');
    await tester.ensureVisible(dish);
    await tester.tap(dish);
    await tester.pumpAndSettle();
    final rice = find.text('Arroz de fideos');
    await tester.ensureVisible(rice);
    await tester.tap(rice);
    await tester.pumpAndSettle();
    await tester.tap(find.text('×2.0'));
    await tester.pumpAndSettle();
    final remember = find.text('Guardar en Mis platos');
    await tester.scrollUntilVisible(remember, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(remember);
    await tester.pumpAndSettle();
    final save = find.text('Guardar en el diario');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(db.saved!.parts.length, 3);
    expect(db.saved!.parts.first.grams, 170);
    expect(db.remembered, isTrue);
  });
}

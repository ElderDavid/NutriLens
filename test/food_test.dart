import 'package:flutter_test/flutter_test.dart';
import 'package:nutrilens_ai/domain/food/food.dart';

void main() {
  test('scales calories for an editable portion', () {
    const food = Food(name: 'Fixture', kcalPer100g: 250, proteinPer100g: 0,
      carbsPer100g: 0, fatPer100g: 0, source: 'test fixture');
    expect(food.caloriesFor(80), 200);
  });
}

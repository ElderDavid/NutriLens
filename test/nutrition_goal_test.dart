import 'package:flutter_test/flutter_test.dart';
import 'package:nutrilens_ai/domain/profile/nutrition_goal.dart';

void main() {
  group('estimateDailyGoal', () {
    test('returns a range for complete adult profile data', () {
      final result = estimateDailyGoal(age: 30, heightCm: 170, weightKg: 75,
        formulaSex: FormulaSex.female, activity: ActivityLevel.sedentary);
      expect(result, isNotNull);
      expect(result!.low, lessThan(result.high));
    });
    test('requires valid adult profile measurements', () {
      expect(estimateDailyGoal(age: 16, heightCm: 160, weightKg: 55,
        formulaSex: FormulaSex.female, activity: ActivityLevel.light), isNull);
      expect(estimateDailyGoal(age: 30, heightCm: null, weightKg: 55,
        formulaSex: FormulaSex.female, activity: ActivityLevel.light), isNull);
    });
    test('withholds a goal below its conservative floor', () {
      final result = estimateDailyGoal(age: 90, heightCm: 150, weightKg: 30,
        formulaSex: FormulaSex.female, activity: ActivityLevel.sedentary);
      expect(result, isNull);
    });
  });
}

enum ActivityLevel {
  sedentary(1.2, 'Poca actividad'),
  light(1.375, 'Actividad ligera'),
  moderate(1.55, 'Actividad moderada'),
  high(1.725, 'Actividad alta');

  const ActivityLevel(this.multiplier, this.label);
  final double multiplier;
  final String label;
}

enum FormulaSex { female, male }

class GoalRange {
  const GoalRange({required this.low, required this.high});
  final int low;
  final int high;
}

/// Initial Mifflin–St Jeor range for adult wellness tracking, not a prescription.
GoalRange? estimateDailyGoal({
  required int? age,
  required double? heightCm,
  required double? weightKg,
  required FormulaSex? formulaSex,
  required ActivityLevel activity,
}) {
  if (age == null || heightCm == null || weightKg == null || formulaSex == null) return null;
  if (age < 18 || age > 100 || heightCm < 100 || heightCm > 250 || weightKg < 30 || weightKg > 350) return null;
  final base = 10 * weightKg + 6.25 * heightCm - 5 * age +
      (formulaSex == FormulaSex.male ? 5 : -161);
  final maintenance = base * activity.multiplier;
  final target = (maintenance - 350).round();
  if (target < 1400) return null;
  return GoalRange(low: target - 100, high: target + 100);
}

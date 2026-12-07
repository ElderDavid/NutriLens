// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../data/local/app_database.dart';
import '../../domain/profile/nutrition_goal.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({required this.database, super.key});
  final AppDatabase database;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  FormulaSex? _sex;
  ActivityLevel _activity = ActivityLevel.sedentary;
  GoalRange? _goal;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) { _loaded = true; _load(); }
  }

  Future<void> _load() async {
    final profile = await widget.database.readProfile();
    if (profile == null || !mounted) return;
    setState(() {
      _age.text = profile['age']?.toString() ?? '';
      _height.text = profile['height_cm']?.toString() ?? '';
      _weight.text = profile['weight_kg']?.toString() ?? '';
      final sex = profile['formula_sex'] as String?;
      _sex = sex == null ? null : FormulaSex.values.byName(sex);
      _activity = ActivityLevel.values.byName(profile['activity'] as String? ?? 'sedentary');
      final low = profile['goal_low'] as int?;
      final high = profile['goal_high'] as int?;
      if (low != null && high != null) _goal = GoalRange(low: low, high: high);
    });
  }

  Future<void> _save() async {
    final age = int.tryParse(_age.text);
    final height = double.tryParse(_height.text.replaceAll(',', '.'));
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));
    final goal = estimateDailyGoal(age: age, heightCm: height, weightKg: weight,
      formulaSex: _sex, activity: _activity);
    if (goal == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Completa datos válidos para mayores de 18 años.')));
      return;
    }
    await widget.database.saveProfile({
      'age': age, 'height_cm': height, 'weight_kg': weight,
      'formula_sex': _sex!.name, 'activity': _activity.name,
      'goal_low': goal.low, 'goal_high': goal.high,
      'goal_kcal': ((goal.low + goal.high) / 2).round(),
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Perfil y objetivo')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Un punto de partida, hecho para ti.', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Tus datos se guardan en este dispositivo. La fórmula ofrece una guía inicial, no una prescripción.'),
      const SizedBox(height: 20),
      TextField(controller: _age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Edad (18+)')),
      const SizedBox(height: 12),
      TextField(controller: _height, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Estatura (cm)')),
      const SizedBox(height: 12),
      TextField(controller: _weight, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Peso actual (kg)')),
      const SizedBox(height: 12),
      DropdownButtonFormField<FormulaSex>(initialValue: _sex,
        decoration: const InputDecoration(labelText: 'Dato requerido por la fórmula'),
        items: const [DropdownMenuItem(value: FormulaSex.female, child: Text('Femenino')),
          DropdownMenuItem(value: FormulaSex.male, child: Text('Masculino'))],
        onChanged: (value) => setState(() => _sex = value)),
      const SizedBox(height: 12),
      DropdownButtonFormField<ActivityLevel>(initialValue: _activity,
        decoration: const InputDecoration(labelText: 'Actividad habitual'),
        items: ActivityLevel.values.map((level) => DropdownMenuItem(value: level, child: Text(level.label))).toList(),
        onChanged: (value) => setState(() => _activity = value ?? _activity)),
      const SizedBox(height: 20),
      if (_goal != null) Text('Rango orientativo: ${_goal!.low}–${_goal!.high} kcal/día'),
      FilledButton(onPressed: _save, child: const Text('Calcular y guardar')),
      const SizedBox(height: 10),
      const Text('Si tienes una condición médica, embarazo o antecedentes de trastornos alimentarios, consulta a un profesional antes de cambiar tu alimentación.'),
    ]));

  @override
  void dispose() { _age.dispose(); _height.dispose(); _weight.dispose(); super.dispose(); }
}

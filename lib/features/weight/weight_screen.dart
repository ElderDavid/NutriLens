// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/local/app_database.dart';

class WeightScreen extends StatefulWidget {
  const WeightScreen({required this.database, super.key});
  final AppDatabase database;
  @override
  State<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends State<WeightScreen> {
  final _value = TextEditingController();
  List<Map<String, Object?>> _weights = [];
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final weights = await widget.database.recentWeights();
    if (mounted) setState(() => _weights = weights);
  }

  Future<void> _add() async {
    final value = double.tryParse(_value.text.replaceAll(',', '.'));
    if (value == null || value < 30 || value > 350) return;
    await widget.database.addWeight(value);
    _value.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
    Text('Tu progreso', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
    const SizedBox(height: 8),
    const Text('El peso fluctúa naturalmente. Mira la tendencia con calma, no un día aislado.'),
    const SizedBox(height: 18),
    Row(children: [Expanded(child: TextField(controller: _value,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Peso en kg'))),
      const SizedBox(width: 8), FilledButton(onPressed: _add, child: const Text('Guardar'))]),
    const SizedBox(height: 12),
    ..._weights.map((item) => Card(child: ListTile(
      leading: const Icon(Icons.monitor_weight_outlined),
      title: Text('${(item['kg'] as num).toStringAsFixed(1)} kg'),
      subtitle: Text(DateFormat('d MMM y · HH:mm', 'es_CO').format(DateTime.parse(item['measured_at'] as String))),
    ))),
  ]);

  @override
  void dispose() { _value.dispose(); super.dispose(); }
}

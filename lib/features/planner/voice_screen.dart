// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/local/caribbean_catalog.dart';
import '../../domain/food/meal.dart';

const plannerChannel = MethodChannel('nutrilens/planner');

Set<String> _words(String s) => searchKey(s)
    .replaceAll(RegExp('[^a-z0-9ñ ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) =>
        w.length > 2 &&
        !{
          'con',
          'sin',
          'una',
          'del',
          'los',
          'las',
          'por',
          'dos',
          'tres',
          'comi',
          'para'
        }.contains(w))
    .map((w) =>
        w.length > 4 && w.endsWith('s') ? w.substring(0, w.length - 1) : w)
    .toSet();
List<Meal> voiceMatches(String transcript) {
  final words = _words(transcript);
  if (words.isEmpty) return [];
  final list = [
    for (final p in ingredients.values) Meal(p.name, [p]),
    ...everydayMeals.values.expand((e) => e)
  ];
  double score(Meal m) {
    final name = _words(m.title);
    final hits = name.intersection(words).length;
    if (hits == 0) return 0;
    return hits * hits / (name.length * words.length);
  }

  final hits = list.where((m) => score(m) > 0).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
  return hits.take(15).toList();
}

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});
  @override
  State<VoiceScreen> createState() => _VoiceState();
}

class _VoiceState extends State<VoiceScreen> {
  final transcript = TextEditingController();
  final selected = <String, Meal>{};
  String? error;
  bool listening = false;
  @override
  void dispose() {
    transcript.dispose();
    super.dispose();
  }

  Future<void> dictate() async {
    setState(() {
      listening = true;
      error = null;
    });
    try {
      final s = await plannerChannel.invokeMethod<String>('dictate');
      if (s != null && mounted) {
        setState(() {
          transcript.text = s;
          selected.clear();
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() => error =
            'El dictado no está disponible. Puedes escribir la comida.');
      }
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Registrar por voz')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text(
            'Dicta los alimentos y cantidades. Android intentará reconocer la voz sin conexión, aunque el servicio de tu teléfono puede usar internet.'),
        FilledButton.icon(
            onPressed: listening ? null : dictate,
            icon: const Icon(Icons.mic_none),
            label: const Text('Iniciar dictado')),
        if (error != null) Text(error!),
        TextField(
            controller: transcript,
            maxLength: 250,
            maxLines: 2,
            onChanged: (_) => setState(selected.clear),
            decoration:
                const InputDecoration(labelText: 'Transcripción editable')),
        if (transcript.text.trim().isNotEmpty) ...[
          const Text(
              'Elige solo lo que comiste. Revisa las cantidades y añade lo que falte en el siguiente paso.'),
          for (final m in voiceMatches(transcript.text))
            CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: selected.containsKey(m.title),
                title: Text(m.title),
                subtitle: Text(m.parts.length > 1
                    ? 'Plato · ${m.parts.length} ingredientes'
                    : 'Ingrediente'),
                onChanged: (v) => setState(() {
                      if (v == true) {
                        selected[m.title] = m;
                      } else {
                        selected.remove(m.title);
                      }
                    })),
          FilledButton(
              onPressed: () => Navigator.pop(
                  context,
                  Meal(transcript.text.trim(),
                      selected.values.expand((m) => m.parts).toList())),
              child: const Text('Revisar porciones')),
        ]
      ]));
}

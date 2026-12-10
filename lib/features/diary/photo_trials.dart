import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/photo_estimator.dart';
import '../../domain/food/meal.dart';
import '../../domain/food/weighed_item.dart';
import '../planner/forms.dart';
import 'plate_photo.dart';
import 'trial_report.dart';
import '../../core/planner_channel.dart';

class PhotoTrials extends StatefulWidget {
  const PhotoTrials(this.db,
      {this.estimator = const BackendPhotoEstimator(),
      this.pick = pickPlatePhoto,
      super.key});
  final AppDatabase db;
  final PhotoEstimator estimator;
  final Future<File?> Function(ImageSource) pick;
  @override
  State<PhotoTrials> createState() => _TrialsState();
}

class _TrialsState extends State<PhotoTrials> {
  late Future<List<DataRowMap>> history = widget.db.trials();
  bool busy = false, expandLatest = false;
  String? error;

  Future<void> start(ImageSource source) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final image = await widget.pick(source);
      if (image == null || !mounted) return;
      final predictions = await widget.estimator.estimate(image);
      if (!mounted) return;
      final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => _WeighPlate(widget.db, predictions, image)));
      if (saved == true && mounted) {
        setState(() {
          expandLatest = true;
          history = widget.db.trials();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e is StateError
            ? e.message
            : 'No se pudo analizar la foto. Vuelve a intentarlo.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> exportTrials(List<DataRowMap> rows) async {
    if (busy || rows.isEmpty) return;
    final method = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Exportar pruebas',
                              style: Theme.of(ctx).textTheme.titleLarge),
                          Text(
                              'El archivo JSON contiene todas las pruebas guardadas (${rows.length}), con fecha, nombres de platos y alimentos, pesos y estimaciones. Puedes adjuntarlo a un chat después de guardarlo.'),
                          ListTile(
                              leading: const Icon(Icons.share_outlined),
                              title: const Text('Compartir archivo'),
                              onTap: () => Navigator.pop(ctx, 'shareTrials')),
                          ListTile(
                              leading: const Icon(Icons.save_alt),
                              title: const Text('Guardar archivo'),
                              onTap: () => Navigator.pop(ctx, 'saveTrials')),
                        ])))));
    if (method == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await plannerChannel
          .invokeMethod<bool>(method, {'report': encodeTrialReport(rows)});
      if (mounted && result == true && method == 'saveTrials') {
        message(context, 'Archivo de pruebas guardado.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'No se pudo exportar el archivo. Puedes volver a intentarlo.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(DataRowMap trial) async {
    if (!await confirm(
        context, '¿Borrar esta prueba?', trial['title'] as String)) {
      return;
    }
    await widget.db.db
        .delete('photo_trials', where: 'id=?', whereArgs: [trial['id']]);
    if (mounted) setState(() => history = widget.db.trials());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Prueba con báscula')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Foto del plato servido',
            style: Theme.of(context).textTheme.headlineSmall),
        const Text(
            'Pesa por separado la porción comestible de cada alimento. Toma la foto sin que se vean los pesos.'),
        const SizedBox(height: 12),
        const Text(
            'Al elegir una imagen, envías la foto a NutriLens y Groq. Los pesos se introducen después y se guardan en tu teléfono.'),
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: busy ? null : () => start(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Tomar foto')),
          OutlinedButton.icon(
              onPressed: busy ? null : () => start(ImageSource.gallery),
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Galería'))
        ]),
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        const SizedBox(height: 24),
        Text('Mis comparaciones',
            style: Theme.of(context).textTheme.titleLarge),
        FutureBuilder(
            future: history,
            builder: (ctx, s) {
              if (s.hasError) {
                return const Text('No se pudo abrir el historial.');
              }
              if (!s.hasData) return const LinearProgressIndicator();
              if (s.data!.isEmpty) {
                return const Text('Aquí aparecerán las pruebas que guardes.');
              }
              return Column(children: [
                OutlinedButton.icon(
                    onPressed: busy ? null : () => exportTrials(s.data!),
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Exportar pruebas')),
                for (final row in s.data!)
                  Card(
                      child: ExpansionTile(
                          key: ValueKey(row['id']),
                          initiallyExpanded:
                              expandLatest && row == s.data!.first,
                          title: Text(row['title'] as String),
                          subtitle: Text(
                              DateFormat('d MMM yyyy · HH:mm', 'es_CO').format(
                                  DateTime.parse(
                                      row['measured_at'] as String))),
                          expandedCrossAxisAlignment: CrossAxisAlignment.start,
                          childrenPadding: const EdgeInsets.all(14),
                          children: [
                        _Comparison(AppDatabase.trialItems(row)),
                        TextButton.icon(
                            onPressed: () => remove(row),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Borrar prueba'))
                      ]))
              ]);
            })
      ]));
}

class _Comparison extends StatelessWidget {
  const _Comparison(this.items);
  final List<WeighedItem> items;
  String result(WeighedItem i) {
    if (i.missed) return 'La IA no lo detectó';
    final diff = i.difference!;
    final direction = diff == 0
        ? 'Coincide con el punto medio'
        : 'La IA calculó ${quantity(diff.abs())} g ${diff > 0 ? 'de más' : 'de menos'}';
    if (i.absent) return 'No estaba en el plato · $direction';
    return '$direction · ${i.covered ? 'dentro' : 'fuera'} del rango';
  }

  @override
  Widget build(BuildContext context) {
    final total = items.fold(0.0, (s, i) => s + i.measured);
    final low = items.fold(0.0, (s, i) => s + (i.low ?? 0)),
        high = items.fold(0.0, (s, i) => s + (i.high ?? 0));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Plato completo', style: Theme.of(context).textTheme.titleMedium),
      Text('Báscula: ${quantity(total)} g · IA: ${range(low, high)} g'),
      const Text(
          'La diferencia se calcula con el punto medio del rango de la IA.'),
      for (final i in items)
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(i.name),
            subtitle: Text([
              'Báscula: ${quantity(i.measured)} g',
              if (!i.missed)
                'IA: ${range(i.low!, i.high!)} g (centro: ${quantity(i.midpoint!)} g)',
              result(i)
            ].join('\n')))
    ]);
  }
}

class _WeightEntry {
  _WeightEntry(this.name, {this.prediction, this.grams = ''});
  final String name;
  final Portion? prediction;
  String grams;
  bool absent = false;

  WeighedItem finish() => WeighedItem(name, absent ? 0 : decimal(grams)!,
      low: prediction?.gramsLow, high: prediction?.gramsHigh);
}

class _WeighPlate extends StatefulWidget {
  const _WeighPlate(this.db, this.predictions, this.photo);
  final AppDatabase db;
  final List<Portion> predictions;
  final File photo;
  @override
  State<_WeighPlate> createState() => _WeighPlateState();
}

class _WeighPlateState extends State<_WeighPlate> {
  late final entries = [
    for (final p in widget.predictions) _WeightEntry(p.name, prediction: p)
  ];
  final form = GlobalKey<FormState>();
  String title = '';
  bool busy = false;
  Future<void> missing() async {
    final fields = await askFields(
        context,
        'Alimento sin detectar',
        [
          const Field('Nombre del alimento'),
          const Field('Gramos pesados', min: 0.1, max: 100000)
        ],
        action: 'Añadir');
    if (fields != null && mounted) {
      setState(() => entries.add(_WeightEntry(fields[0], grams: fields[1])));
    }
  }

  Future<void> save() async {
    if (busy || entries.isEmpty || !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      final measured = entries.map((e) => e.finish()).toList();
      final names = measured
          .where((i) => !i.absent)
          .map((i) => i.name)
          .take(3)
          .join(', ');
      await widget.db.saveTrial(
          title.trim().isNotEmpty
              ? title.trim()
              : (names.isEmpty ? 'Prueba de plato' : names),
          measured);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        message(context, 'No se pudo guardar. Puedes volver a intentarlo.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Pesos de la báscula')),
      body: Form(
          key: form,
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.file(widget.photo,
                        height: 140,
                        fit: BoxFit.contain,
                        errorBuilder: (_, e, s) => const SizedBox.shrink()),
                    TextFormField(
                        maxLength: 120,
                        decoration: const InputDecoration(
                            labelText: 'Nombre del plato (opcional)'),
                        onChanged: (s) => title = s),
                    Text(
                        widget.predictions.isEmpty
                            ? 'La IA no detectó alimentos. Añade los que pesaste.'
                            : 'Anota los gramos de cada alimento detectado. Si la IA confundió uno, marca «No estaba» y añade el correcto.',
                        style: Theme.of(context).textTheme.bodyLarge),
                    for (final entry in entries)
                      Card(
                          key: ObjectKey(entry),
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(entry.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium),
                                    if (entry.prediction != null)
                                      CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: const Text(
                                              'No estaba en el plato'),
                                          value: entry.absent,
                                          onChanged: (v) => setState(
                                              () => entry.absent = v == true))
                                    else
                                      TextButton(
                                          onPressed: () => setState(
                                              () => entries.remove(entry)),
                                          child: const Text(
                                              'Quitar alimento añadido')),
                                    if (!entry.absent)
                                      TextFormField(
                                          initialValue: entry.grams,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          decoration: const InputDecoration(
                                              labelText: 'Gramos pesados',
                                              suffixText: 'g'),
                                          onChanged: (s) => entry.grams = s,
                                          validator: (s) {
                                            final n = decimal(s);
                                            return n == null ||
                                                    !n.isFinite ||
                                                    n < 0.1 ||
                                                    n > 100000
                                                ? 'Introduce un peso entre 0,1 y 100.000 g'
                                                : null;
                                          }),
                                  ]))),
                    OutlinedButton.icon(
                        onPressed: busy ? null : missing,
                        icon: const Icon(Icons.add),
                        label: const Text('Añadir alimento sin detectar')),
                    FilledButton(
                        onPressed: busy || entries.isEmpty ? null : save,
                        child: const Text('Guardar y comparar'))
                  ]))));
}

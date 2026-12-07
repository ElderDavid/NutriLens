import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/photo_estimator.dart';
import '../../domain/food/meal.dart';
import 'catalog_screen.dart';

class MealEditor extends StatefulWidget {
  const MealEditor(this.db, this.day, {this.initial, this.existing, super.key});
  final AppDatabase db;
  final DateTime day;
  final Meal? initial;
  final DiaryMeal? existing;
  @override
  State<MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<MealEditor> {
  late final title = TextEditingController(text: seed?.title ?? '');
  Meal? get seed => widget.existing?.meal ?? widget.initial;
  late final parts = <Portion>[...?seed?.parts];
  late String category = widget.existing?.category ??
      switch (DateTime.now().hour) {
        < 11 => 'Desayuno',
        < 15 => 'Almuerzo',
        < 18 => 'Merienda',
        _ => 'Cena'
      };
  bool remember = false, busy = false;
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  void message(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  Future<void> add() async {
    final meal = await Navigator.push<Meal>(
        context,
        MaterialPageRoute(
            builder: (_) => CatalogScreen(widget.db, category: category)));
    if (meal != null && mounted) {
      setState(() {
        if (parts.isEmpty && title.text.isEmpty) title.text = meal.title;
        parts.addAll(meal.parts);
      });
    }
  }

  Future<void> edit(int index) async {
    final p = parts[index];
    var input = p.grams.toStringAsFixed(p.grams % 1 == 0 ? 0 : 1);
    String? error;
    final result = await showDialog<Portion>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    title: Text(p.name),
                    content: SingleChildScrollView(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                          Text(
                              '${p.measure} · ${range(p.gramsLow, p.gramsHigh)} g · ${range(p.kcalLow, p.kcalHigh)} kcal'),
                          const SizedBox(height: 12),
                          const Text('Multiplicar la porción actual'),
                          Wrap(spacing: 6, children: [
                            for (final factor in [0.5, 1.5, 2.0])
                              ActionChip(
                                  label: Text('×$factor'),
                                  onPressed: () =>
                                      Navigator.pop(ctx, p.scaled(factor)))
                          ]),
                          TextFormField(
                              initialValue: input,
                              onChanged: (s) => input = s,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                  labelText: 'Peso comestible en gramos',
                                  errorText: error)),
                        ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () {
                            final n =
                                double.tryParse(input.replaceAll(',', '.'));
                            if (n == null ||
                                !n.isFinite ||
                                n <= 0 ||
                                n > 10000) {
                              update(() => error =
                                  'Ingresa entre 0 y 10.000 g, mayor que cero');
                              return;
                            }
                            Navigator.pop(ctx, p.atGrams(n));
                          },
                          child: const Text('Aplicar'))
                    ])));
    if (result != null && mounted) setState(() => parts[index] = result);
  }

  Future<void> photo() async {
    final src = await showDialog<ImageSource>(
        context: context,
        builder: (ctx) =>
            SimpleDialog(title: const Text('Analizar una foto'), children: [
              const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Text(
                      'Al elegir una foto, envías la imagen a NutriLens y Groq. Revisa los alimentos y sus rangos antes de guardar.')),
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, ImageSource.camera),
                  child: const Text('Tomar foto')),
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
                  child: const Text('Elegir de la galería')),
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar')),
            ]));
    if (src == null || !mounted) return;
    setState(() => busy = true);
    try {
      final pic = await ImagePicker().pickImage(
          source: src,
          maxHeight: 900,
          maxWidth: 900,
          imageQuality: 85,
          requestFullMetadata: false);
      if (pic == null) return;
      final items =
          await const BackendPhotoEstimator().estimate(File(pic.path));
      if (!mounted) return;
      if (items.isEmpty) {
        message(
            'No se reconocieron alimentos. Prueba otra foto o añade ingredientes.');
        return;
      }
      setState(() => parts.addAll(items));
      message(
          'Revisa las porciones y quita cualquier alimento identificado por error.');
    } catch (e) {
      if (mounted) {
        message(e is StateError
            ? e.message
            : 'No se pudo analizar la foto. Puedes añadir ingredientes.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy || parts.isEmpty) return;
    setState(() => busy = true);
    try {
      final now = DateTime.now();
      final day = widget.day;
      final at = widget.existing?.time ??
          DateTime(
              day.year, day.month, day.day, now.hour, now.minute, now.second);
      await widget.db.saveMeal(
          Meal(
              title.text.trim().isEmpty
                  ? parts.map((p) => p.name).join(' + ')
                  : title.text.trim(),
              parts),
          at,
          category,
          id: widget.existing?.id,
          remember: remember);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        message('No se guardó. Inténtalo de nuevo.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(
              widget.existing == null ? 'Registrar comida' : 'Editar comida')),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 6, children: [
          for (final c in {...mealTimes, category})
            ChoiceChip(
                label: Text(c),
                selected: c == category,
                onSelected: busy ? null : (_) => setState(() => category = c))
        ]),
        const SizedBox(height: 12),
        TextField(
            controller: title,
            maxLength: 160,
            decoration: const InputDecoration(
                labelText: 'Nombre de la comida (opcional)')),
        FilledButton.icon(
            onPressed: busy ? null : add,
            icon: const Icon(Icons.add),
            label: const Text('Añadir plato o ingrediente')),
        OutlinedButton.icon(
            onPressed: busy ? null : photo,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Identificar por foto')),
        if (busy) const LinearProgressIndicator(),
        if (parts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Porciones', style: Theme.of(context).textTheme.titleLarge),
          for (var i = 0; i < parts.length; i++)
            Card(
                child: ListTile(
                    onTap: busy ? null : () => edit(i),
                    title: Text(parts[i].name),
                    subtitle: Text(
                        '${parts[i].measure}\n${range(parts[i].gramsLow, parts[i].gramsHigh)} g · ${range(parts[i].kcalLow, parts[i].kcalHigh)} kcal · Editar'),
                    trailing: IconButton(
                        tooltip: 'Quitar ${parts[i].name}',
                        onPressed: busy
                            ? null
                            : () => setState(() => parts.removeAt(i)),
                        icon: const Icon(Icons.close)))),
          ListTile(
              title: const Text('Total estimado'),
              subtitle: const Text('Puede variar según la receta y el aceite.'),
              trailing: Text(Meal('', parts).calories)),
          CheckboxListTile(
              value: remember,
              onChanged: busy ? null : (v) => setState(() => remember = v!),
              title: const Text('Guardar en Mis platos')),
        ],
        const SizedBox(height: 12),
        FilledButton(
            onPressed: parts.isEmpty || busy ? null : save,
            child: const Text('Guardar en el diario')),
      ])));
}

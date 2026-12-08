import 'dart:io';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/photo_estimator.dart';
import '../../domain/food/meal.dart';
import 'catalog_screen.dart';
import '../../core/theme.dart';
import '../../data/local/caribbean_catalog.dart';

class MealEditor extends StatefulWidget {
  const MealEditor(this.db, this.day,
      {this.initial, this.existing, this.startPhoto = false, super.key});
  final bool startPhoto;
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
  File? preview;
  @override
  void initState() {
    super.initState();
    if (widget.startPhoto) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) photo();
      });
    }
  }

  void step(int index, int direction) {
    final p = parts[index];
    final unit = p.unitGrams ?? p.grams;
    final weight = p.grams + direction * unit / 2;
    if (weight <= 0 || weight > 10000) return;
    setState(() => parts[index] = p.scaled(weight / p.grams));
  }

  Future<void> correct(int index) async {
    final p = parts[index];
    final group = preparationGroups
            .where((ids) => ids.contains(p.catalogId))
            .firstOrNull ??
        <String>[];
    final chosen = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) {
          String query = '';
          return StatefulBuilder(
              builder: (ctx, update) => SafeArea(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Column(children: [
                        Text('¿Qué alimento o preparación era?',
                            style: sectionTitle),
                        const SizedBox(height: 10),
                        TextField(
                            decoration: const InputDecoration(
                                labelText: 'Buscar ingrediente'),
                            onChanged: (s) =>
                                update(() => query = searchKey(s))),
                        Expanded(
                            child: ListView(children: [
                          for (final id in {...group, ...ingredients.keys})
                            if (searchKey(ingredients[id]!.name)
                                .contains(query))
                              ListTile(
                                  title: Text(ingredients[id]!.name),
                                  subtitle: Text(ingredients[id]!.measure),
                                  trailing: id == p.catalogId
                                      ? const Icon(Icons.check)
                                      : null,
                                  onTap: () => Navigator.pop(ctx, id))
                        ]))
                      ]))));
        });
    if (chosen != null && mounted) {
      setState(() => parts[index] =
          catalogPortion(chosen, p.gramsLow, p.gramsHigh, fromPhoto: true));
    }
  }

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
      setState(() {
        preview = File(pic.path);
        parts.addAll(items);
      });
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

  Widget _portionCard(int index) {
    final p = parts[index];
    final unit = p.unitGrams ?? p.grams;
    final count = p.grams / unit;
    return Card(
        child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: TextButton(
                        onPressed: busy ? null : () => edit(index),
                        style: TextButton.styleFrom(
                            alignment: Alignment.centerLeft),
                        child: Text(p.name,
                            style: const TextStyle(
                                color: ink,
                                fontSize: 17,
                                fontWeight: FontWeight.w600)))),
                IconButton(
                    tooltip: 'Quitar ${p.name}',
                    icon: const Icon(Icons.close),
                    onPressed: busy
                        ? null
                        : () => setState(() => parts.removeAt(index)))
              ]),
              Text(p.measure),
              Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                        onPressed: busy ? null : () => edit(index),
                        child: Text(
                            '${range(p.gramsLow, p.gramsHigh)} g · ${range(p.kcalLow, p.kcalHigh)} kcal')),
                    DecoratedBox(
                        decoration: BoxDecoration(
                            color: const Color(0xffedf1e6),
                            borderRadius: BorderRadius.circular(12)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                              tooltip: 'Restar media porción de ${p.name}',
                              onPressed: busy || count <= 0.5
                                  ? null
                                  : () => step(index, -1),
                              icon: const Icon(Icons.remove)),
                          Semantics(
                              label: 'Porciones',
                              child: Text(count
                                  .toStringAsFixed(count % 1 == 0 ? 0 : 1)
                                  .replaceAll('.', ','))),
                          IconButton(
                              tooltip: 'Añadir media porción de ${p.name}',
                              onPressed: busy || p.grams + unit / 2 > 10000
                                  ? null
                                  : () => step(index, 1),
                              icon: const Icon(Icons.add)),
                        ])),
                  ]),
              if (p.fromPhoto)
                TextButton.icon(
                    onPressed: busy ? null : () => correct(index),
                    icon: const Icon(Icons.tune),
                    label: Text(p.catalogId == null
                        ? 'Identificar en el catálogo'
                        : preparationGroups.first.contains(p.catalogId)
                            ? '¿Asado, cocido o frito?'
                            : 'Corregir alimento o preparación')),
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          backgroundColor: leaf,
          foregroundColor: Colors.white,
          titleTextStyle: sectionTitle.copyWith(color: Colors.white),
          title: Text(
              widget.existing == null ? 'Revisa tu plato' : 'Editar comida')),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: FilledButton(
                  onPressed: parts.isEmpty || busy ? null : save,
                  child: const Text('Guardar en el diario')))),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        if (preview != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.file(preview!,
                      height: 155,
                      fit: BoxFit.cover,
                      semanticLabel: 'Foto del plato en revisión'))),
        TextField(
            controller: title,
            maxLength: 160,
            style: sectionTitle,
            decoration: const InputDecoration(
                labelText: 'Nombre de la comida (opcional)', counterText: '')),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (final c in {...mealTimes, category})
            ChoiceChip(
                label: Text(c),
                selected: c == category,
                onSelected: busy ? null : (_) => setState(() => category = c))
        ]),
        if (busy) const LinearProgressIndicator(),
        if (parts.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Porciones', style: sectionTitle),
          const Text('Ajusta las cantidades a lo que comiste.'),
          for (var i = 0; i < parts.length; i++) _portionCard(i),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: busy ? null : add,
            icon: const Icon(Icons.add),
            label: const Text('Añadir plato o ingrediente')),
        TextButton.icon(
            onPressed: busy ? null : photo,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Identificar por foto')),
        if (parts.isNotEmpty) ...[
          const Divider(),
          Text('Total estimado · ${Meal('', parts).calories}',
              style: sectionTitle),
          const Text('Puede variar según la receta y el aceite.'),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: remember,
              onChanged: busy ? null : (v) => setState(() => remember = v!),
              title: const Text('Guardar en Mis platos')),
        ],
      ])));
}

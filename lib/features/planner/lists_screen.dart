// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/local/app_database.dart';
import 'forms.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen(this.db, {super.key});
  final AppDatabase db;
  @override
  State<ShoppingScreen> createState() => _ShoppingState();
}

class _ShoppingState extends State<ShoppingScreen> {
  late Future<List<DataRowMap>> rows = widget.db.shopping();
  void reload() {
    if (mounted) setState(() => rows = widget.db.shopping());
  }

  Future<void> edit([DataRowMap? row]) async {
    final f = await askFields(
        context, row == null ? 'Añadir compra' : 'Editar compra', [
      Field('Producto', value: row?['name'] as String? ?? ''),
      Field('Cantidad',
          value: quantity(row?['quantity'] as num? ?? 1),
          min: 0.01,
          max: 1000000),
      Field('Unidad', value: row?['unit'] as String? ?? 'unidades'),
    ]);
    if (f == null) return;
    final data = {'name': f[0], 'quantity': decimal(f[1]), 'unit': f[2]};
    if (row == null) {
      await widget.db.db.insert('shopping', data);
    } else {
      await widget.db.db
          .update('shopping', data, where: 'id=?', whereArgs: [row['id']]);
    }
    reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Compras')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: edit,
          icon: const Icon(Icons.add),
          label: const Text('Añadir producto')),
      body: FutureBuilder(
          future: rows,
          builder: (ctx, s) {
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  const Text(
                      'Puedes añadir productos o traer ingredientes desde Mis recetas. Los gramos de una receta corresponden al alimento tal como se registró.'),
                  for (final r in s.data!)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                            value: r['checked'] == 1,
                            onChanged: (v) async {
                              await widget.db.db.update(
                                  'shopping', {'checked': v == true ? 1 : 0},
                                  where: 'id=?', whereArgs: [r['id']]);
                              reload();
                            }),
                        title: Text(r['name'] as String),
                        subtitle: Text(
                            '${quantity(r['quantity'] as num)} ${r['unit']}'),
                        onTap: () => edit(r),
                        trailing: IconButton(
                            tooltip: 'Borrar producto',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (await confirm(context, '¿Borrar producto?',
                                  r['name'] as String)) {
                                await widget.db.db.delete('shopping',
                                    where: 'id=?', whereArgs: [r['id']]);
                                reload();
                              }
                            })),
                ]);
          }));
}

class HabitsScreen extends StatefulWidget {
  const HabitsScreen(this.db, this.initialDay, {super.key});
  final AppDatabase db;
  final DateTime initialDay;
  @override
  State<HabitsScreen> createState() => _HabitsState();
}

class _HabitsState extends State<HabitsScreen> {
  late DateTime day = widget.initialDay;
  late Future<List<DataRowMap>> rows = widget.db.habits(day);
  void reload() {
    if (mounted) setState(() => rows = widget.db.habits(day));
  }

  final units = {'Antojo': '/5', 'Sueño': 'h', 'Actividad': 'min'};
  Future<void> edit(String kind, [DataRowMap? row]) async {
    final labels = {
      'Antojo': 'Intensidad (1 a 5)',
      'Sueño': 'Horas dormidas ese día',
      'Actividad': 'Minutos de actividad'
    };
    final date = row == null ? day : DateTime.parse(row['day'] as String);
    final f = await askFields(
        context, '$kind · ${DateFormat('d MMM', 'es_CO').format(date)}', [
      Field(labels[kind]!,
          value: row == null ? '' : quantity(row['amount'] as num),
          min: kind == 'Sueño' ? 0 : 1,
          max: kind == 'Actividad'
              ? 1440
              : kind == 'Sueño'
                  ? 24
                  : 5,
          integer: kind != 'Sueño'),
      Field('Nota (opcional)',
          value: row?['note'] as String? ?? '', optional: true, lines: 2)
    ]);
    if (f == null) return;
    await widget.db
        .saveHabit(kind, date, decimal(f[0])!, f[1], id: row?['id'] as int?);
    reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Hábitos')),
      body: FutureBuilder(
          future: rows,
          builder: (ctx, s) {
            if (!s.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final records = s.data!,
                sleep = records.where((r) => r['kind'] == 'Sueño');
            final minutes = records
                .where((r) => r['kind'] == 'Actividad')
                .fold<num>(0, (n, r) => n + (r['amount'] as num));
            return ListView(padding: const EdgeInsets.all(16), children: [
              TextButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: day,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now());
                    if (d != null && mounted) {
                      day = d;
                      reload();
                    }
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: Text(DateFormat('d MMMM yyyy', 'es_CO').format(day))),
              const Text(
                  'Añade lo que quieras seguir. Para el sueño se guarda un total por día.'),
              Wrap(spacing: 6, children: [
                for (final kind in units.keys)
                  ActionChip(
                      label: Text(kind),
                      avatar: const Icon(Icons.add, size: 16),
                      onPressed: () => edit(kind))
              ]),
              const SizedBox(height: 20),
              Text('Últimos 7 días',
                  style: Theme.of(context).textTheme.titleLarge),
              Text(
                  '${plannerDay(DateTime(day.year, day.month, day.day - 6))} — ${plannerDay(day)}'),
              if (records.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Aún no hay registros en estos días.'))
              else
                Card(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  'Antojos registrados: ${records.where((r) => r['kind'] == 'Antojo').length}'),
                              Text(
                                  'Actividad registrada: ${quantity(minutes)} min'),
                              Text(sleep.isEmpty
                                  ? 'Sueño: sin registros'
                                  : 'Sueño medio: ${quantity(sleep.fold<num>(0, (n, r) => n + (r['amount'] as num)) / sleep.length)} h en ${sleep.length} días registrados'),
                            ]))),
              for (final r in records)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        "${r['kind']} · ${quantity(r['amount'] as num)} ${units[r['kind']]}"),
                    subtitle: Text(
                        [r['day'], if (r['note'] != '') r['note']].join(' · ')),
                    onTap: () => edit(r['kind'] as String, r),
                    trailing: IconButton(
                        tooltip: 'Borrar registro',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, '¿Borrar registro?',
                              "${r['kind']} · ${r['day']}")) {
                            await widget.db.db.delete('habits',
                                where: 'id=?', whereArgs: [r['id']]);
                            reload();
                          }
                        })),
            ]);
          }));
}

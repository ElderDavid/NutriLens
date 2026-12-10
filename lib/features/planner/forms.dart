// ignore: deprecated_member_use
import 'package:flutter/material.dart';

String quantity(num n) =>
    n == n.round() ? n.round().toString() : n.toStringAsFixed(1);
double? decimal(String? input) =>
    double.tryParse((input ?? '').trim().replaceAll(',', '.'));

class Field {
  const Field(this.label,
      {this.value = '',
      this.min,
      this.max,
      this.integer = false,
      this.optional = false,
      this.lines = 1});
  final String label, value;
  final double? min, max;
  final bool integer, optional;
  final int lines;
}

Future<List<String>?> askFields(
    BuildContext context, String title, List<Field> fields,
    {String action = 'Guardar'}) {
  final form = GlobalKey<FormState>();
  final values = fields.map((f) => f.value).toList();
  return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(title),
              content: Form(
                  key: form,
                  child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final (i, f) in fields.indexed)
                      Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: TextFormField(
                            initialValue: f.value,
                            decoration: InputDecoration(labelText: f.label),
                            keyboardType: f.min == null
                                ? TextInputType.text
                                : TextInputType.numberWithOptions(
                                    decimal: !f.integer),
                            maxLines: f.lines,
                            maxLength: f.min == null
                                ? (f.lines > 1 ? 2000 : 120)
                                : null,
                            onChanged: (s) => values[i] = s.trim(),
                            validator: (s) {
                              if ((s ?? '').trim().isEmpty) {
                                return f.optional
                                    ? null
                                    : 'Completa este campo';
                              }
                              if (f.min != null) {
                                final n = decimal(s);
                                if (n == null ||
                                    !n.isFinite ||
                                    n < f.min! ||
                                    n > f.max! ||
                                    (f.integer && n != n.round())) {
                                  return 'Usa un valor de ${quantity(f.min!)} a ${quantity(f.max!)}';
                                }
                              }
                              return null;
                            },
                          )),
                  ]))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(ctx, values);
                      }
                    },
                    child: Text(action))
              ]));
}

Future<bool> confirm(BuildContext context, String title, String detail,
        {String action = 'Borrar'}) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) =>
            AlertDialog(title: Text(title), content: Text(detail), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(action))
            ])) ??
    false;

void message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

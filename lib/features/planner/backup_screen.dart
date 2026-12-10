// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/local/app_database.dart';
import 'forms.dart';
import 'voice_screen.dart' show plannerChannel;

class BackupScreen extends StatefulWidget {
  const BackupScreen(this.db, {super.key});
  final AppDatabase db;
  @override
  State<BackupScreen> createState() => _BackupState();
}

class _BackupState extends State<BackupScreen> {
  bool busy = true, linked = false;
  List<Map> versions = [];
  String? error;
  @override
  void initState() {
    super.initState();
    refresh().catchError((Object e) {
      if (mounted) {
        setState(() =>
            error = 'No se pudo leer la carpeta. Puedes volver a vincularla.');
      }
    }).whenComplete(() {
      if (mounted) setState(() => busy = false);
    });
  }

  Future<void> refresh() async {
    final active = await plannerChannel.invokeMethod<bool>('linked') ?? false;
    if (mounted) setState(() => linked = active);
    final items = active
        ? await plannerChannel.invokeListMethod<dynamic>('versions')
        : null;
    if (mounted) setState(() => versions = (items ?? []).cast<Map>());
  }

  Future<String?> password(bool creating) async {
    String value = '', repeat = '';
    final key = GlobalKey<FormState>();
    return showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title:
                    Text(creating ? 'Proteger copia' : 'Abrir copia cifrada'),
                content: Form(
                    key: key,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      if (creating)
                        const Text(
                            'Guarda esta contraseña. La necesitarás para recuperar la copia en otro teléfono.'),
                      TextFormField(
                          obscureText: true,
                          enableSuggestions: false,
                          autocorrect: false,
                          maxLength: 256,
                          decoration:
                              const InputDecoration(labelText: 'Contraseña'),
                          onChanged: (s) => value = s,
                          validator: (s) => (s ?? '').length < 10
                              ? 'Usa al menos 10 caracteres'
                              : null),
                      if (creating)
                        TextFormField(
                            obscureText: true,
                            enableSuggestions: false,
                            autocorrect: false,
                            maxLength: 256,
                            decoration: const InputDecoration(
                                labelText: 'Repite la contraseña'),
                            onChanged: (s) => repeat = s,
                            validator: (_) => repeat != value
                                ? 'Las contraseñas deben coincidir'
                                : null)
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () {
                        if (key.currentState!.validate()) {
                          Navigator.pop(ctx, value);
                        }
                      },
                      child: const Text('Continuar'))
                ]));
  }

  Future<void> run(String op, [Map? version]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      switch (op) {
        case 'link':
          if (!await confirm(context, '¿Vincular una carpeta?',
              'Elige una carpeta personal. Si pertenece a un servicio en la nube, ese proveedor recibirá las copias cifradas cuando pulses Publicar copia.',
              action: 'Elegir carpeta')) {
            return;
          }
          await plannerChannel.invokeMethod<bool>(op);
        case 'unlink':
          await plannerChannel.invokeMethod<bool>(op);
        case 'export':
        case 'push':
          final pass = await password(true);
          if (pass == null) return;
          final snapshot = await widget.db.snapshot();
          final done = await plannerChannel
              .invokeMethod<bool>(op, {'password': pass, 'snapshot': snapshot});
          if (done == true && mounted) {
            message(context, 'Copia cifrada guardada en el destino elegido.');
          }
        case 'import':
        case 'pull':
          final pass = await password(false);
          if (pass == null) return;
          final s = await plannerChannel.invokeMethod<String>(
              op, {'password': pass, 'id': version?['id']});
          if (s == null || !mounted) return;
          if (!await confirm(context, '¿Reemplazar los datos de este teléfono?',
              'La copia sustituirá el diario, perfil, peso, recetas, favoritos, compras, hábitos y pruebas con báscula locales. Puedes exportar primero tus datos actuales.',
              action: 'Restaurar')) {
            return;
          }
          await widget.db.restoreSnapshot(s);
          if (mounted) message(context, 'Datos restaurados.');
        case 'delete':
          if (!await confirm(
              context, '¿Borrar esta copia?', version!['name'] as String)) {
            return;
          }
          await plannerChannel.invokeMethod<bool>(op, {'id': version['id']});
        case 'erase':
          if (!await confirm(context, '¿Borrar todos los datos locales?',
              'Se borrarán el perfil y todos los registros de este teléfono. Las copias que ya exportaste se gestionan por separado.')) {
            return;
          }
          await widget.db.clearPersonalData();
          if (mounted) message(context, 'Datos locales borrados.');
      }
      await refresh();
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => error = e.message ?? 'El destino no está disponible.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'No se pudo completar la operación. Revisa el archivo o el destino.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Mis datos')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        Text('Copia personal', style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Exporta tus registros en un archivo cifrado. Tú eliges dónde guardarlo.'),
        Wrap(spacing: 8, children: [
          OutlinedButton(
              onPressed: busy ? null : () => run('export'),
              child: const Text('Exportar archivo')),
          OutlinedButton(
              onPressed: busy ? null : () => run('import'),
              child: const Text('Importar archivo'))
        ]),
        const Divider(height: 32),
        Text('Sincronización manual',
            style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Vincula la misma carpeta en tus teléfonos. Publica una copia desde uno y restaura esa versión en el otro. Cada publicación crea una versión completa.'),
        TextButton(
            onPressed: busy ? null : () => run('link'),
            child: Text(linked ? 'Cambiar carpeta' : 'Vincular carpeta')),
        if (linked) ...[
          FilledButton(
              onPressed: busy ? null : () => run('push'),
              child: const Text('Publicar copia')),
          TextButton(
              onPressed: busy ? null : () => run('refresh'),
              child: const Text('Actualizar versiones')),
          if (versions.isEmpty && !busy)
            const Text('Aún no hay copias en esta carpeta.'),
          for (final v in versions)
            ListTile(
                title: Text(v['name'] as String),
                subtitle: const Text(
                    'Fecha del archivo en UTC · tocar para restaurar'),
                onTap: busy ? null : () => run('pull', v),
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Borrar copia',
                    onPressed: busy ? null : () => run('delete', v))),
          TextButton(
              onPressed: busy ? null : () => run('unlink'),
              child: const Text('Desvincular carpeta')),
        ],
        const Divider(height: 32),
        TextButton(
            onPressed: busy ? null : () => run('erase'),
            child: const Text('Borrar datos del teléfono'))
      ]));
}

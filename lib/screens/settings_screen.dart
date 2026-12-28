import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../services/native_bridge.dart';

class SettingsScreen extends StatefulWidget {
  final HabitStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _notificationsGranted = false;
  bool _exactAlarmsAllowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissionStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissionStatus();
    }
  }

  Future<void> _refreshPermissionStatus() async {
    final granted = await NativeBridge.hasNotificationPermission();
    final exact = await NativeBridge.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() {
      _notificationsGranted = granted;
      _exactAlarmsAllowed = exact;
    });
  }

  Future<void> _requestOrOpenNotifications() async {
    final granted = await NativeBridge.requestNotificationPermission();
    if (!granted) {
      await NativeBridge.openNotificationSettings();
    }
    await _refreshPermissionStatus();
  }

  Future<void> _sendTestNotification() async {
    if (!_notificationsGranted) {
      final granted = await NativeBridge.requestNotificationPermission();
      await _refreshPermissionStatus();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Concede permiso de notificaciones para probar el aviso.',
              ),
            ),
          );
        }
        return;
      }
    }
    final ok = await NativeBridge.sendTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Notificación de prueba enviada (revisa tu barra y tu reloj).'
              : 'Disponible al compilar en Android.',
        ),
      ),
    );
  }

  Future<void> _showExportDialog() async {
    final jsonStr = widget.store.exportBackupJson();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exportar respaldo JSON'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Copia este respaldo y guárdalo en tus notas o archivos. Todo es 100% local.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              height: 180,
              width: double.maxFinite,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  jsonStr,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: jsonStr));
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Respaldo JSON copiado al portapapeles'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar JSON'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar respaldo JSON'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pega aquí tu respaldo JSON. Esto reemplazará los hábitos actuales.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
              decoration: const InputDecoration(
                hintText: '{"app": "HabitGrid", ...}',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) {
                controller.text = data!.text!;
              }
            },
            child: const Text('Pegar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final count =
                    await widget.store.importBackupJson(controller.text.trim());
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Se importaron $count hábitos correctamente'),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error al importar: $e')),
                  );
                }
              }
            },
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCategoryDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva categoría'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nombre de la categoría',
            hintText: 'Ej. Idiomas',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              await widget.store.addCustomCategory(controller.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final s = widget.store.settings;
        final archived = widget.store.archivedHabits;
        final activeHabits = widget.store.allActiveHabitsSorted;
        final validPinnedId = activeHabits.any((h) => h.id == s.widgetHabitId)
            ? s.widgetHabitId
            : null;
        final activeRemindersCount =
            activeHabits.where((h) => h.reminderEnabled).length;

        return Scaffold(
          appBar: AppBar(title: const Text('Ajustes')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Apariencia',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              SegmentedButton<AppThemeChoice>(
                segments: const [
                  ButtonSegment(value: AppThemeChoice.system, label: Text('Auto')),
                  ButtonSegment(value: AppThemeChoice.light, label: Text('Claro')),
                  ButtonSegment(value: AppThemeChoice.dark, label: Text('Oscuro')),
                  ButtonSegment(value: AppThemeChoice.amoled, label: Text('AMOLED')),
                ],
                selected: {s.themeChoice},
                onSelectionChanged: (sel) {
                  widget.store.updateSettings(s.copyWith(themeChoice: sel.first));
                },
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('La semana inicia en lunes'),
                subtitle: const Text('Desactiva para iniciar en domingo'),
                value: s.weekStartsOnMonday,
                onChanged: (v) => widget.store
                    .updateSettings(s.copyWith(weekStartsOnMonday: v)),
              ),
              SwitchListTile(
                title: const Text('Mostrar barra de categorías'),
                value: s.showCategoryBar,
                onChanged: (v) =>
                    widget.store.updateSettings(s.copyWith(showCategoryBar: v)),
              ),
              const Divider(height: 28),

              const Text(
                'Recordatorios y notificaciones',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _notificationsGranted
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: _notificationsGranted
                      ? const Color(0xFF22C55E)
                      : Colors.amber,
                ),
                title: Text(
                  _notificationsGranted
                      ? 'Notificaciones activas'
                      : 'Permiso de notificaciones pendiente',
                ),
                subtitle: Text(
                  '$activeRemindersCount recordatorio(s) programado(s) · 100% offline',
                ),
                trailing: TextButton(
                  onPressed: _requestOrOpenNotifications,
                  child: Text(_notificationsGranted ? 'Ajustes' : 'Activar'),
                ),
              ),
              if (!_exactAlarmsAllowed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.alarm_outlined,
                    color: Colors.amber,
                  ),
                  title: const Text('Alarmas exactas desactivadas'),
                  subtitle: const Text(
                    'Permite alarmas exactas en Android 12+ para puntualidad al minuto.',
                  ),
                  trailing: TextButton(
                    onPressed: () => NativeBridge.openExactAlarmSettings(),
                    child: const Text('Permitir'),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: FilledButton.tonalIcon(
                  onPressed: _sendTestNotification,
                  icon: const Icon(Icons.notifications_outlined),
                  label: const Text('Probar notificación'),
                ),
              ),
              const Divider(height: 28),

              const Text(
                'Widgets de pantalla de inicio',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Hábito destacado (HabitGrid · Cuadrícula)',
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isDense: true,
                    isExpanded: true,
                    value: validPinnedId,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Automático (primer hábito activo)'),
                      ),
                      ...activeHabits.map(
                        (h) => DropdownMenuItem<String?>(
                          value: h.id,
                          child: Text(
                            '${h.emoji} ${h.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) => widget.store.setPinnedWidgetHabit(val),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Para agregar un widget: mantén presionado un espacio libre en tu pantalla de inicio → Widgets → HabitGrid (elige "Hoy" o "Cuadrícula").',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const Divider(height: 28),

              const Text(
                'Hábitos completados hoy',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              SegmentedButton<CompletedFilterMode>(
                segments: const [
                  ButtonSegment(
                    value: CompletedFilterMode.keepInPlace,
                    label: Text('Mantener'),
                  ),
                  ButtonSegment(
                    value: CompletedFilterMode.moveToBottom,
                    label: Text('Al final'),
                  ),
                  ButtonSegment(
                    value: CompletedFilterMode.hideCompleted,
                    label: Text('Ocultar'),
                  ),
                ],
                selected: {s.completedFilter},
                onSelectionChanged: (sel) {
                  widget.store
                      .updateSettings(s.copyWith(completedFilter: sel.first));
                },
              ),
              const Divider(height: 28),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.label_outline_rounded),
                title: const Text('Agregar categoría personalizada'),
                subtitle:
                    Text('${widget.store.allCategories.length} categorías disponibles'),
                trailing: const Icon(Icons.add),
                onTap: _showAddCategoryDialog,
              ),
              const Divider(height: 28),

              const Text(
                'Respaldo local (Sin nube)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('Exportar datos a JSON'),
                subtitle: const Text('Copia todos tus hábitos, historial y notas'),
                onTap: _showExportDialog,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_rounded),
                title: const Text('Importar respaldo JSON'),
                subtitle: const Text('Restaura tus hábitos en este dispositivo'),
                onTap: _showImportDialog,
              ),
              const Divider(height: 28),

              Text(
                'Hábitos archivados (${archived.length})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              if (archived.isEmpty)
                Text(
                  'No tienes hábitos archivados.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              else
                ...archived.map((h) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(h.emoji, style: const TextStyle(fontSize: 22)),
                    title: Text(h.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Restaurar',
                          icon: const Icon(Icons.unarchive_outlined),
                          onPressed: () => widget.store.archiveHabit(h.id, false),
                        ),
                        IconButton(
                          tooltip: 'Eliminar',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                          onPressed: () => widget.store.deleteHabit(h.id),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  'HabitGrid v2.0.0 · 100% Offline',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

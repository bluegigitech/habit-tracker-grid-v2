import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../utils/date_utils.dart';
import '../utils/streak_calculator.dart';
import '../widgets/heatmap_grid.dart';
import '../widgets/monthly_chart.dart';
import 'habit_editor_screen.dart';

class HabitDetailScreen extends StatefulWidget {
  final HabitStore store;
  final String habitId;

  const HabitDetailScreen({
    super.key,
    required this.store,
    required this.habitId,
  });

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  late DateTime _calendarMonth;

  @override
  void initState() {
    super.initState();
    final now = HabitDateUtils.today();
    _calendarMonth = DateTime(now.year, now.month, 1);
  }

  Future<void> _openDayEditor(Habit habit, DateTime date) async {
    final accent = Color(habit.colorValue);
    final currentVal = habit.valueForDate(date);
    final currentNote = habit.noteForDate(date);

    final valController = TextEditingController(
      text: currentVal == currentVal.roundToDouble()
          ? currentVal.toInt().toString()
          : currentVal.toString(),
    );
    final noteController = TextEditingController(text: currentNote);
    bool toggleChecked = currentVal > 0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    HabitDateUtils.formatReadable(date),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (habit.type == HabitType.boolean || habit.type == HabitType.quit)
                    Theme(
                      data: Theme.of(ctx).copyWith(
                        colorScheme: Theme.of(ctx).colorScheme.copyWith(
                              primary: habit.type == HabitType.quit
                                  ? Colors.redAccent
                                  : accent,
                            ),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          habit.type == HabitType.quit
                              ? 'Registrar recaída este día'
                              : 'Hábito completado este día',
                        ),
                        value: toggleChecked,
                        onChanged: (v) => setModalState(() => toggleChecked = v),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: valController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText:
                                  'Valor registrado${habit.unit.isNotEmpty ? ' (${habit.unit})' : ''}',
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () {
                            valController.text = habit.dailyGoal ==
                                    habit.dailyGoal.roundToDouble()
                                ? habit.dailyGoal.toInt().toString()
                                : habit.dailyGoal.toString();
                          },
                          child: const Text('Meta'),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Nota del día (opcional)',
                      hintText: '¿Qué funcionó bien o qué se interpuso?',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: () async {
                        double finalVal;
                        if (habit.type == HabitType.boolean ||
                            habit.type == HabitType.quit) {
                          finalVal = toggleChecked ? 1.0 : 0.0;
                        } else {
                          finalVal = double.tryParse(
                                valController.text.replaceAll(',', '.'),
                              ) ??
                              0.0;
                        }
                        await widget.store.setDayEntry(
                          habit.id,
                          date,
                          finalVal,
                          note: noteController.text.trim(),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: const Text(
                        'Guardar cambios',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showShareCardDialog(Habit habit, HabitStats stats) {
    bool darkCard = true;
    bool showStreak = true;
    bool showDesc = true;
    final accent = Color(habit.colorValue);

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Tarjeta de progreso'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: darkCard ? const Color(0xFF0E0E11) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: accent.withAlpha(110), width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(habit.emoji, style: const TextStyle(fontSize: 24)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  habit.name,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: darkCard ? Colors.white : Colors.black87,
                                  ),
                                ),
                              ),
                              if (showStreak)
                                Text(
                                  '🔥 ${stats.currentStreak}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                            ],
                          ),
                          if (showDesc && habit.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              habit.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: darkCard ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Theme(
                            data: darkCard ? ThemeData.dark() : ThemeData.light(),
                            child: HeatmapGrid(
                              habit: habit,
                              weekStartsOnMonday:
                                  widget.store.settings.weekStartsOnMonday,
                              weeks: 18,
                              cellSize: 10,
                              spacing: 2.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Total: ${stats.totalCompletions} · Mejor racha: ${stats.bestStreak} ${stats.streakUnitLabel}',
                            style: TextStyle(
                              fontSize: 11,
                              color: darkCard ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('Fondo oscuro'),
                          selected: darkCard,
                          onSelected: (v) => setDialogState(() => darkCard = v),
                        ),
                        FilterChip(
                          label: const Text('Racha'),
                          selected: showStreak,
                          onSelected: (v) => setDialogState(() => showStreak = v),
                        ),
                        FilterChip(
                          label: const Text('Descripción'),
                          selected: showDesc,
                          onSelected: (v) => setDialogState(() => showDesc = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Toma una captura de pantalla para compartir tu racha.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final habit = widget.store.byId(widget.habitId);
        if (habit == null) {
          return const Scaffold(
            body: Center(child: Text('Hábito no encontrado')),
          );
        }

        final accent = Color(habit.colorValue);
        final isPinned = widget.store.settings.widgetHabitId == habit.id;
        final stats = StreakCalculator.compute(
          habit,
          weekStartsOnMonday: widget.store.settings.weekStartsOnMonday,
        );
        final monthlyPoints = StreakCalculator.monthlyCompletions(habit, monthsCount: 6);
        final notesEntries = habit.entries.entries
            .where((e) => e.value.note.trim().isNotEmpty)
            .toList()
          ..sort((a, b) => b.key.compareTo(a.key));

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text(habit.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    habit.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              if (!habit.archived)
                IconButton(
                  tooltip: isPinned
                      ? 'Quitar del widget de cuadrícula'
                      : 'Fijar en el widget de cuadrícula',
                  icon: Icon(
                    isPinned ? Icons.widgets_rounded : Icons.widgets_outlined,
                    color: isPinned ? accent : null,
                  ),
                  onPressed: () async {
                    await widget.store.setPinnedWidgetHabit(
                      isPinned ? null : habit.id,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isPinned
                                ? 'Se quitó este hábito como principal en el widget.'
                                : 'Fijado en el widget HabitGrid · Cuadrícula.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              IconButton(
                tooltip: 'Tarjeta para compartir',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () => _showShareCardDialog(habit, stats),
              ),
              IconButton(
                tooltip: 'Editar hábito',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HabitEditorScreen(
                        store: widget.store,
                        existingHabit: habit,
                      ),
                    ),
                  );
                },
              ),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'archive') {
                    await widget.store.archiveHabit(habit.id, !habit.archived);
                    if (context.mounted) Navigator.of(context).pop();
                  } else if (value == 'delete') {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('¿Eliminar hábito?'),
                        content: const Text(
                          'Se borrará permanentemente todo su historial y notas.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                            ),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Eliminar'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await widget.store.deleteHabit(habit.id);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(habit.archived ? 'Restaurar hábito' : 'Archivar hábito'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Eliminar permanentemente',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (habit.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    habit.description,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),

              if (habit.reminderEnabled || isPinned)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (habit.reminderEnabled)
                        ActionChip(
                          avatar: Icon(
                            Icons.notifications_active_rounded,
                            size: 16,
                            color: accent,
                          ),
                          label: Text(
                            'Recordatorio ${habit.formattedReminderTime}',
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => HabitEditorScreen(
                                  store: widget.store,
                                  existingHabit: habit,
                                ),
                              ),
                            );
                          },
                        ),
                      if (isPinned)
                        Chip(
                          avatar: Icon(
                            Icons.widgets_rounded,
                            size: 16,
                            color: accent,
                          ),
                          label: const Text('Fijado en widget'),
                        ),
                    ],
                  ),
                ),

              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: 'Racha actual',
                      value: '${stats.currentStreak} ${stats.streakUnitLabel}',
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: 'Mejor racha',
                      value: '${stats.bestStreak} ${stats.streakUnitLabel}',
                      accent: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: 'Total completados',
                      value: '${stats.totalCompletions}',
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: 'Consistencia (30d)',
                      value: '${stats.consistencyRate.toStringAsFixed(0)}%',
                      accent: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              const Text(
                'Historial del año (toca un cuadro para editar)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: HeatmapGrid(
                  habit: habit,
                  weekStartsOnMonday: widget.store.settings.weekStartsOnMonday,
                  weeks: 52,
                  cellSize: 13.0,
                  spacing: 3.5,
                  onDayTap: (date) => _openDayEditor(habit, date),
                ),
              ),
              const SizedBox(height: 22),

              Row(
                children: [
                  const Text(
                    'Calendario mensual',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () {
                      setState(() {
                        _calendarMonth = DateTime(
                          _calendarMonth.year,
                          _calendarMonth.month - 1,
                          1,
                        );
                      });
                    },
                  ),
                  Text(
                    HabitDateUtils.formatMonthYear(_calendarMonth),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () {
                      setState(() {
                        _calendarMonth = DateTime(
                          _calendarMonth.year,
                          _calendarMonth.month + 1,
                          1,
                        );
                      });
                    },
                  ),
                ],
              ),
              _buildMonthlyCalendar(habit, accent),
              const SizedBox(height: 22),

              const Text(
                'Completados por mes',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: MonthlyBarChart(points: monthlyPoints, color: accent),
              ),
              const SizedBox(height: 22),

              const Text(
                'Notas registradas',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              if (notesEntries.isEmpty)
                Text(
                  'Toca cualquier día en el calendario para añadir una nota.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              else
                ...notesEntries.map((entry) {
                  final date = HabitDateUtils.fromKey(entry.key);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      onTap: () => _openDayEditor(habit, date),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            HabitDateUtils.formatReadable(date),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(entry.value.note),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 36),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMonthlyCalendar(Habit habit, Color accent) {
    final today = HabitDateUtils.today();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weekMon = widget.store.settings.weekStartsOnMonday;
    final headers = weekMon
        ? HabitDateUtils.shortWeekdaysMonFirst
        : HabitDateUtils.shortWeekdaysSunFirst;

    final firstOfMonth = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final leadingBlanks = weekMon
        ? (firstOfMonth.weekday - 1)
        : (firstOfMonth.weekday % 7);
    final totalDays = HabitDateUtils.daysInMonth(
      _calendarMonth.year,
      _calendarMonth.month,
    );

    final cells = <Widget>[];
    for (int i = 0; i < leadingBlanks; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int day = 1; day <= totalDays; day++) {
      final date = DateTime(_calendarMonth.year, _calendarMonth.month, day);
      final isFuture = date.isAfter(today);
      final isToday = HabitDateUtils.isSameDay(date, today);
      final completed = !isFuture && habit.isCompletedOn(date);
      final slip = !isFuture && habit.isSlipOn(date);
      final hasNote = habit.noteForDate(date).trim().isNotEmpty;

      cells.add(
        GestureDetector(
          onTap: isFuture ? null : () => _openDayEditor(habit, date),
          child: Container(
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: slip
                  ? Colors.redAccent
                  : (completed
                      ? accent
                      : (isFuture
                          ? Colors.transparent
                          : (isDark
                              ? Colors.white.withAlpha(15)
                              : Colors.black.withAlpha(12)))),
              borderRadius: BorderRadius.circular(10),
              border: isToday
                  ? Border.all(
                      color: isDark ? Colors.white : Colors.black87,
                      width: 1.5,
                    )
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: (completed || slip)
                        ? Colors.white
                        : (isFuture
                            ? (isDark ? Colors.white24 : Colors.black26)
                            : null),
                  ),
                ),
                if (hasNote)
                  Positioned(
                    bottom: 4,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: (completed || slip) ? Colors.white : accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: headers
                .map(
                  (h) => Expanded(
                    child: Center(
                      child: Text(
                        h,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: cells,
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _StatBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

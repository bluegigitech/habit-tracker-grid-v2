import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../utils/date_utils.dart';
import '../widgets/habit_card.dart';
import 'habit_detail_screen.dart';
import 'habit_editor_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final HabitStore store;

  const HomeScreen({super.key, required this.store});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _reordering = false;
  late DateTime _overviewMonth;

  @override
  void initState() {
    super.initState();
    final now = HabitDateUtils.today();
    _overviewMonth = DateTime(now.year, now.month, 1);
  }

  Future<void> _openValueQuickDialog(Habit habit, DateTime date) async {
    final controller = TextEditingController(
      text: habit.valueForDate(date) == habit.valueForDate(date).roundToDouble()
          ? habit.valueForDate(date).toInt().toString()
          : habit.valueForDate(date).toString(),
    );
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${habit.emoji} ${habit.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cantidad de hoy${habit.unit.isNotEmpty ? ' (${habit.unit})' : ''}',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(controller.text.replaceAll(',', '.')) ?? 0.0;
              await widget.store.setDayEntry(habit.id, date, val);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Guardar'),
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
        if (!widget.store.loaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final settings = widget.store.settings;
        final habits = widget.store.activeHabits;
        final today = HabitDateUtils.today();

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'HabitGrid',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              IconButton(
                tooltip: 'Cambiar vista',
                icon: Icon(
                  settings.viewMode == DashboardViewMode.grid
                      ? Icons.grid_view_rounded
                      : (settings.viewMode == DashboardViewMode.compact
                          ? Icons.view_week_rounded
                          : Icons.calendar_month_rounded),
                ),
                onPressed: () {
                  final next = DashboardViewMode.values[
                      (settings.viewMode.index + 1) % DashboardViewMode.values.length];
                  widget.store.updateSettings(settings.copyWith(viewMode: next));
                },
              ),
              if (habits.length > 1 && settings.viewMode != DashboardViewMode.monthly)
                IconButton(
                  tooltip: _reordering ? 'Terminar orden' : 'Reordenar hábitos',
                  icon: Icon(
                    _reordering ? Icons.check_rounded : Icons.swap_vert_rounded,
                  ),
                  onPressed: () => setState(() => _reordering = !_reordering),
                ),
              IconButton(
                tooltip: 'Ajustes',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SettingsScreen(store: widget.store),
                    ),
                  );
                },
              ),
            ],
          ),
          body: Column(
            children: [
              if (settings.showCategoryBar) _buildCategoryBar(),
              Expanded(
                child: habits.isEmpty
                    ? _buildEmptyState()
                    : _reordering
                        ? _buildReorderableList(habits)
                        : (settings.viewMode == DashboardViewMode.monthly
                            ? _buildMonthlyOverview(habits)
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                                itemCount: habits.length,
                                itemBuilder: (context, index) {
                                  final habit = habits[index];
                                  if (settings.viewMode == DashboardViewMode.compact) {
                                    return HabitCompactCard(
                                      habit: habit,
                                      weekStartsOnMonday: settings.weekStartsOnMonday,
                                      onTapCard: () => _openDetail(habit.id),
                                      onTapDay: (d) =>
                                          widget.store.quickTapDay(habit.id, d),
                                    );
                                  }
                                  return HabitGridCard(
                                    habit: habit,
                                    weekStartsOnMonday: settings.weekStartsOnMonday,
                                    onTapCard: () => _openDetail(habit.id),
                                    onQuickAction: () =>
                                        widget.store.quickTapDay(habit.id, today),
                                    onLongPressAction: (habit.type == HabitType.count ||
                                            habit.type == HabitType.measure)
                                        ? () => _openValueQuickDialog(habit, today)
                                        : null,
                                  );
                                },
                              )),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => HabitEditorScreen(store: widget.store),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Hábito'),
          ),
        );
      },
    );
  }

  Widget _buildCategoryBar() {
    final categories = widget.store.allCategories;
    final selected = widget.store.selectedCategory;

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Todos'),
              selected: selected == null,
              onSelected: (_) => widget.store.selectCategory(null),
            ),
          ),
          ...categories.map((cat) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(cat),
                selected: selected == cat,
                onSelected: (_) => widget.store.selectCategory(
                  selected == cat ? null : cat,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildReorderableList(List<Habit> habits) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
      itemCount: habits.length,
      onReorder: (oldIndex, newIndex) {
        widget.store.reorderActiveHabits(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final h = habits[index];
        return Card(
          key: ValueKey(h.id),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Text(h.emoji, style: const TextStyle(fontSize: 22)),
            title: Text(h.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: const Icon(Icons.drag_handle_rounded),
          ),
        );
      },
    );
  }

  Widget _buildMonthlyOverview(List<Habit> habits) {
    final today = HabitDateUtils.today();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final daysCount = HabitDateUtils.daysInMonth(
      _overviewMonth.year,
      _overviewMonth.month,
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _overviewMonth = DateTime(
                      _overviewMonth.year,
                      _overviewMonth.month - 1,
                      1,
                    );
                  });
                },
              ),
              Text(
                HabitDateUtils.formatMonthYear(_overviewMonth),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _overviewMonth = DateTime(
                      _overviewMonth.year,
                      _overviewMonth.month + 1,
                      1,
                    );
                  });
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.92,
            ),
            itemCount: habits.length,
            itemBuilder: (context, index) {
              final h = habits[index];
              final accent = Color(h.colorValue);
              return GestureDetector(
                onTap: () => _openDetail(h.id),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withAlpha(20)
                          : Colors.black.withAlpha(15),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(h.emoji, style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              h.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            crossAxisSpacing: 3,
                            mainAxisSpacing: 3,
                          ),
                          itemCount: daysCount,
                          itemBuilder: (_, dayIdx) {
                            final d = DateTime(
                              _overviewMonth.year,
                              _overviewMonth.month,
                              dayIdx + 1,
                            );
                            final future = d.isAfter(today);
                            final slip = !future && h.isSlipOn(d);
                            final prog = future ? 0.0 : h.progressForDate(d);

                            Color c;
                            if (future) {
                              c = isDark
                                  ? Colors.white.withAlpha(10)
                                  : Colors.black.withAlpha(10);
                            } else if (slip) {
                              c = Colors.redAccent;
                            } else if (prog <= 0) {
                              c = isDark
                                  ? Colors.white.withAlpha(22)
                                  : Colors.black.withAlpha(18);
                            } else {
                              c = accent.withAlpha((100 + prog * 155).round());
                            }
                            return Container(
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final hasFilter = widget.store.selectedCategory != null ||
        widget.store.settings.completedFilter == CompletedFilterMode.hideCompleted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🟩', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              hasFilter
                  ? 'No hay hábitos visibles con este filtro'
                  : 'Empieza tu primera cuadrícula',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              hasFilter
                  ? 'Cambia de categoría o muestra los hábitos completados.'
                  : 'Crea un hábito en 10 segundos y llena un cuadro cada día. Todo se guarda en tu teléfono.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(String habitId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HabitDetailScreen(
          store: widget.store,
          habitId: habitId,
        ),
      ),
    );
  }
}

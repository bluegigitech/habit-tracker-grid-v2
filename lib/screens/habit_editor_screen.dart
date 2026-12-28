import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../services/native_bridge.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';

class HabitEditorScreen extends StatefulWidget {
  final HabitStore store;
  final Habit? existingHabit;

  const HabitEditorScreen({
    super.key,
    required this.store,
    this.existingHabit,
  });

  @override
  State<HabitEditorScreen> createState() => _HabitEditorScreenState();
}

class _HabitEditorScreenState extends State<HabitEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _emojiController;
  late TextEditingController _goalController;
  late TextEditingController _unitController;

  late int _selectedColor;
  late HabitType _selectedType;
  late GoalPeriod _selectedPeriod;
  late int _periodTarget;
  late Set<int> _activeWeekdays;
  late Set<String> _selectedCategories;

  late bool _reminderEnabled;
  late TimeOfDay _reminderTime;
  late Set<int> _reminderWeekdays;

  bool get _isEditing => widget.existingHabit != null;

  @override
  void initState() {
    super.initState();
    final h = widget.existingHabit;
    _nameController = TextEditingController(text: h?.name ?? '');
    _descController = TextEditingController(text: h?.description ?? '');
    _emojiController = TextEditingController(text: h?.emoji ?? '🔥');
    _goalController = TextEditingController(
      text: h != null
          ? (h.dailyGoal == h.dailyGoal.roundToDouble()
              ? h.dailyGoal.toInt().toString()
              : h.dailyGoal.toString())
          : '1',
    );
    _unitController = TextEditingController(text: h?.unit ?? '');
    _selectedColor = h?.colorValue ?? HabitConstants.paletteColors.first;
    _selectedType = h?.type ?? HabitType.boolean;
    _selectedPeriod = h?.goalPeriod ?? GoalPeriod.daily;
    _periodTarget = h?.periodTarget ?? 3;
    _activeWeekdays = Set<int>.from(h?.activeWeekdays ?? [1, 2, 3, 4, 5, 6, 7]);
    _selectedCategories = Set<String>.from(h?.categories ?? []);

    _reminderEnabled = h?.reminderEnabled ?? false;
    _reminderTime = TimeOfDay(
      hour: h?.reminderHour ?? 9,
      minute: h?.reminderMinute ?? 0,
    );
    _reminderWeekdays = Set<int>.from(
      h?.reminderWeekdays ?? _activeWeekdays,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _emojiController.dispose();
    _goalController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _toggleReminder(bool enabled) async {
    if (enabled) {
      final hasPerm = await NativeBridge.hasNotificationPermission();
      if (!hasPerm) {
        final granted = await NativeBridge.requestNotificationPermission();
        if (!granted && mounted && NativeBridge.isSupported) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Activa las notificaciones en Ajustes para recibir este recordatorio.',
              ),
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _reminderEnabled = true;
        if (_reminderWeekdays.isEmpty) {
          _reminderWeekdays = Set<int>.from(_activeWeekdays);
        }
      });
    } else {
      setState(() => _reminderEnabled = false);
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
      helpText: 'Hora del recordatorio',
    );
    if (picked != null && mounted) {
      setState(() => _reminderTime = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_activeWeekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona al menos un día activo.')),
      );
      return;
    }
    if (_reminderEnabled && _reminderWeekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un día para el recordatorio.'),
        ),
      );
      return;
    }

    final parsedGoal =
        double.tryParse(_goalController.text.replaceAll(',', '.')) ?? 1.0;
    final effectiveGoal =
        (_selectedType == HabitType.boolean || _selectedType == HabitType.quit)
            ? 1.0
            : (parsedGoal <= 0 ? 1.0 : parsedGoal);
    final emojiText = _emojiController.text.trim().isEmpty
        ? '🔥'
        : _emojiController.text.trim();

    if (_isEditing) {
      final updated = widget.existingHabit!.copyWith(
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        emoji: emojiText,
        colorValue: _selectedColor,
        type: _selectedType,
        dailyGoal: effectiveGoal,
        unit: _unitController.text.trim(),
        goalPeriod:
            _selectedType == HabitType.quit ? GoalPeriod.daily : _selectedPeriod,
        periodTarget: _periodTarget,
        activeWeekdays: _activeWeekdays.toList()..sort(),
        categories: _selectedCategories.toList(),
        reminderEnabled: _reminderEnabled,
        reminderHour: _reminderTime.hour,
        reminderMinute: _reminderTime.minute,
        reminderWeekdays: _reminderWeekdays.toList()..sort(),
      );
      await widget.store.updateHabit(updated);
    } else {
      final created = Habit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        emoji: emojiText,
        colorValue: _selectedColor,
        type: _selectedType,
        dailyGoal: effectiveGoal,
        unit: _unitController.text.trim(),
        goalPeriod:
            _selectedType == HabitType.quit ? GoalPeriod.daily : _selectedPeriod,
        periodTarget: _periodTarget,
        activeWeekdays: _activeWeekdays.toList()..sort(),
        categories: _selectedCategories.toList(),
        createdAt: HabitDateUtils.today(),
        reminderEnabled: _reminderEnabled,
        reminderHour: _reminderTime.hour,
        reminderMinute: _reminderTime.minute,
        reminderWeekdays: _reminderWeekdays.toList()..sort(),
      );
      await widget.store.addHabit(created);
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_selectedColor);
    final categories = widget.store.allCategories;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar hábito' : 'Nuevo hábito'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: accent),
              onPressed: _save,
              child: const Text('Guardar', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  child: TextFormField(
                    controller: _emojiController,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28),
                    decoration: InputDecoration(
                      labelText: 'Ícono',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Nombre del hábito',
                      hintText: 'Ej. Leer 20 páginas',
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Escribe un nombre' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: HabitConstants.suggestedEmojis.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final emoji = HabitConstants.suggestedEmojis[index];
                  final selected = _emojiController.text.trim() == emoji;
                  return GestureDetector(
                    onTap: () => setState(() => _emojiController.text = emoji),
                    child: Container(
                      width: 42,
                      decoration: BoxDecoration(
                        color: selected
                            ? accent.withAlpha(65)
                            : Theme.of(context).colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(11),
                        border: selected
                            ? Border.all(color: accent, width: 1.5)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(emoji, style: const TextStyle(fontSize: 20)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Descripción (opcional)',
                hintText: 'Ej. Antes de dormir, sin celular',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'Tipo de hábito',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTypeChip(HabitType.boolean, 'Sí / No', Icons.check_circle_outline),
                _buildTypeChip(HabitType.count, 'Contador', Icons.plus_one_rounded),
                _buildTypeChip(HabitType.measure, 'Medición', Icons.straighten_rounded),
                _buildTypeChip(HabitType.quit, 'Dejar hábito', Icons.shield_outlined),
              ],
            ),
            if (_selectedType == HabitType.quit)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Cada día cuenta automáticamente como limpio. Solo toca el botón si hubo una recaída.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (_selectedType == HabitType.count || _selectedType == HabitType.measure) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _goalController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Meta diaria',
                        hintText: _selectedType == HabitType.count ? 'Ej. 8' : 'Ej. 5.0',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _unitController,
                      decoration: InputDecoration(
                        labelText: 'Unidad (opcional)',
                        hintText: _selectedType == HabitType.count ? 'vasos, págs' : 'km, min, L',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            if (_selectedType != HabitType.quit) ...[
              const SizedBox(height: 20),
              const Text(
                'Frecuencia de racha',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 8),
              SegmentedButton<GoalPeriod>(
                segments: const [
                  ButtonSegment(value: GoalPeriod.daily, label: Text('Diario')),
                  ButtonSegment(value: GoalPeriod.weekly, label: Text('Semanal')),
                  ButtonSegment(value: GoalPeriod.monthly, label: Text('Mensual')),
                ],
                selected: {_selectedPeriod},
                onSelectionChanged: (s) {
                  setState(() {
                    _selectedPeriod = s.first;
                    if (_selectedPeriod == GoalPeriod.weekly && _periodTarget > 7) {
                      _periodTarget = 3;
                    } else if (_selectedPeriod == GoalPeriod.monthly && _periodTarget < 2) {
                      _periodTarget = 15;
                    }
                  });
                },
              ),
              if (_selectedPeriod == GoalPeriod.daily) ...[
                const SizedBox(height: 12),
                Text(
                  'Días activos (los desmarcados son descanso y no rompen racha):',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (idx) {
                    final dayNum = idx + 1;
                    final active = _activeWeekdays.contains(dayNum);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (active) {
                            _activeWeekdays.remove(dayNum);
                          } else {
                            _activeWeekdays.add(dayNum);
                          }
                        });
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: active
                              ? accent
                              : Theme.of(context).colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          HabitDateUtils.shortWeekdaysMonFirst[idx],
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : null,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      _selectedPeriod == GoalPeriod.weekly
                          ? 'Meta: $_periodTarget veces por semana'
                          : 'Meta: $_periodTarget días al mes',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _periodTarget > 1
                          ? () => setState(() => _periodTarget--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      onPressed: _periodTarget <
                              (_selectedPeriod == GoalPeriod.weekly ? 7 : 31)
                          ? () => setState(() => _periodTarget++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ],
            ],

            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _reminderEnabled
                      ? accent.withAlpha(110)
                      : Theme.of(context).colorScheme.outlineVariant.withAlpha(90),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      _reminderEnabled
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                      color: _reminderEnabled ? accent : null,
                    ),
                    title: const Text(
                      'Recordatorio local',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      '100% offline. Se duplica en tu reloj inteligente.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _reminderEnabled,
                    onChanged: _toggleReminder,
                  ),
                  if (_reminderEnabled) ...[
                    const Divider(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule_rounded),
                      title: const Text('Hora de aviso'),
                      trailing: FilledButton.tonal(
                        onPressed: _pickReminderTime,
                        child: Text(
                          _formatTime(_reminderTime),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      onTap: _pickReminderTime,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Repetir los días:',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (idx) {
                        final dayNum = idx + 1;
                        final active = _reminderWeekdays.contains(dayNum);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (active) {
                                _reminderWeekdays.remove(dayNum);
                              } else {
                                _reminderWeekdays.add(dayNum);
                              }
                            });
                          },
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: active
                                  ? accent
                                  : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              HabitDateUtils.shortWeekdaysMonFirst[idx],
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : null,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 22),
            const Text(
              'Color del mapa de calor',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: HabitConstants.paletteColors.map((cVal) {
                final selected = _selectedColor == cVal;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = cVal),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(cVal),
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 22),
            const Text(
              'Categorías',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: categories.map((cat) {
                final selected = _selectedCategories.contains(cat);
                return FilterChip(
                  label: Text(cat),
                  selected: selected,
                  selectedColor: accent.withAlpha(55),
                  onSelected: (val) {
                    setState(() {
                      if (val) {
                        _selectedCategories.add(cat);
                      } else {
                        _selectedCategories.remove(cat);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeChip(HabitType type, String label, IconData icon) {
    final selected = _selectedType == type;
    final accent = Color(_selectedColor);
    return ChoiceChip(
      avatar: Icon(icon, size: 18, color: selected ? accent : null),
      label: Text(label),
      selected: selected,
      selectedColor: accent.withAlpha(50),
      onSelected: (_) => setState(() => _selectedType = type),
    );
  }
}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/habit.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import 'native_bridge.dart';

class HabitStore extends ChangeNotifier {
  static const String _habitsKey = 'habitgrid_habits_v1';
  static const String _settingsKey = 'habitgrid_settings_v1';

  List<Habit> _habits = [];
  AppSettings _settings = const AppSettings();
  bool _loaded = false;
  String? _selectedCategory;

  bool get loaded => _loaded;
  AppSettings get settings => _settings;
  String? get selectedCategory => _selectedCategory;

  List<String> get allCategories {
    final set = <String>{
      ...HabitConstants.defaultCategories,
      ..._settings.customCategories,
    };
    return set.toList();
  }

  List<Habit> get allActiveHabitsSorted {
    return _habits.where((h) => !h.archived).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  }

  List<Habit> get activeHabits {
    final list = allActiveHabitsSorted;

    List<Habit> filtered = list;
    if (_selectedCategory != null) {
      filtered = list
          .where((h) => h.categories.contains(_selectedCategory))
          .toList();
    }

    final today = HabitDateUtils.today();
    switch (_settings.completedFilter) {
      case CompletedFilterMode.keepInPlace:
        return filtered;
      case CompletedFilterMode.moveToBottom:
        final open = filtered.where((h) => !h.isCompletedOn(today)).toList();
        final done = filtered.where((h) => h.isCompletedOn(today)).toList();
        return [...open, ...done];
      case CompletedFilterMode.hideCompleted:
        return filtered.where((h) => !h.isCompletedOn(today)).toList();
    }
  }

  List<Habit> get archivedHabits {
    return _habits.where((h) => h.archived).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  }

  Habit? byId(String id) {
    for (final h in _habits) {
      if (h.id == id) return h;
    }
    return null;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsJson = prefs.getString(_settingsKey);

    if (settingsJson != null && settingsJson.isNotEmpty) {
      try {
        _settings = AppSettings.fromJson(
          jsonDecode(settingsJson) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    // Check if widgets or notification actions modified habits while app was closed
    final widgetUpdatedJson = await NativeBridge.consumeWidgetChanges();
    final habitsJson = (widgetUpdatedJson != null && widgetUpdatedJson.isNotEmpty)
        ? widgetUpdatedJson
        : prefs.getString(_habitsKey);

    if (habitsJson != null && habitsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(habitsJson) as List<dynamic>;
        _habits = decoded
            .whereType<Map<String, dynamic>>()
            .map(Habit.fromJson)
            .toList();
      } catch (_) {
        _habits = [];
      }
    }

    _loaded = true;
    notifyListeners();

    // Ensure native mirror, alarms, and widgets are up to date on launch
    await _persist();
  }

  Future<void> syncFromNativeIfDirty() async {
    if (!_loaded) return;
    final updatedJson = await NativeBridge.consumeWidgetChanges();
    if (updatedJson == null || updatedJson.isEmpty) return;

    try {
      final decoded = jsonDecode(updatedJson) as List<dynamic>;
      _habits = decoded
          .whereType<Map<String, dynamic>>()
          .map(Habit.fromJson)
          .toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_habitsKey, updatedJson);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final habitsEncoded = jsonEncode(_habits.map((h) => h.toJson()).toList());
    final settingsEncoded = jsonEncode(_settings.toJson());
    await prefs.setString(_habitsKey, habitsEncoded);
    await prefs.setString(_settingsKey, settingsEncoded);
    await NativeBridge.syncNative(
      habitsJson: habitsEncoded,
      settingsJson: settingsEncoded,
    );
  }

  void selectCategory(String? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings updated) async {
    _settings = updated;
    notifyListeners();
    await _persist();
  }

  Future<void> setPinnedWidgetHabit(String? habitId) async {
    _settings = habitId == null
        ? _settings.copyWith(clearWidgetHabitId: true)
        : _settings.copyWith(widgetHabitId: habitId);
    notifyListeners();
    await NativeBridge.setPinnedHabitId(habitId);
    await _persist();
  }

  Future<void> addCustomCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    if (allCategories.contains(trimmed)) return;
    final updated = [..._settings.customCategories, trimmed];
    await updateSettings(_settings.copyWith(customCategories: updated));
  }

  Future<void> addHabit(Habit habit) async {
    final nextOrder = _habits.isEmpty
        ? 0
        : _habits.map((h) => h.orderIndex).reduce((a, b) => a > b ? a : b) + 1;
    _habits.add(habit.copyWith(orderIndex: nextOrder));
    notifyListeners();
    await _persist();
  }

  Future<void> updateHabit(Habit updated) async {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;
    _habits[idx] = updated;
    notifyListeners();
    await _persist();
  }

  Future<void> archiveHabit(String id, bool archive) async {
    final idx = _habits.indexWhere((h) => h.id == id);
    if (idx == -1) return;
    _habits[idx] = _habits[idx].copyWith(archived: archive);
    if (archive && _settings.widgetHabitId == id) {
      _settings = _settings.copyWith(clearWidgetHabitId: true);
      await NativeBridge.setPinnedHabitId(null);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> deleteHabit(String id) async {
    _habits.removeWhere((h) => h.id == id);
    if (_settings.widgetHabitId == id) {
      _settings = _settings.copyWith(clearWidgetHabitId: true);
      await NativeBridge.setPinnedHabitId(null);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> reorderActiveHabits(int oldIndex, int newIndex) async {
    final list = _habits.where((h) => !h.archived).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= list.length) return;

    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);

    for (int i = 0; i < list.length; i++) {
      final idx = _habits.indexWhere((h) => h.id == list[i].id);
      if (idx != -1) {
        _habits[idx] = _habits[idx].copyWith(orderIndex: i);
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<void> quickTapDay(String habitId, DateTime date) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final habit = _habits[idx];
    final key = HabitDateUtils.toKey(date);
    final existing = habit.entries[key];
    final currentVal = existing?.value ?? 0.0;
    final note = existing?.note ?? '';

    double nextVal;
    if (habit.type == HabitType.boolean || habit.type == HabitType.quit) {
      nextVal = currentVal > 0 ? 0.0 : 1.0;
    } else if (habit.type == HabitType.count) {
      if (currentVal >= habit.dailyGoal) {
        nextVal = 0.0;
      } else {
        nextVal = currentVal + 1.0;
      }
    } else {
      nextVal = currentVal >= habit.dailyGoal ? 0.0 : habit.dailyGoal;
    }

    await setDayEntry(habitId, date, nextVal, note: note);
  }

  Future<void> setDayEntry(
    String habitId,
    DateTime date,
    double value, {
    String? note,
  }) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    final habit = _habits[idx];
    final key = HabitDateUtils.toKey(date);
    final updatedEntries = Map<String, DayEntry>.from(habit.entries);
    final finalNote = note ?? habit.entries[key]?.note ?? '';

    if (value <= 0 && finalNote.trim().isEmpty) {
      updatedEntries.remove(key);
    } else {
      updatedEntries[key] = DayEntry(value: value < 0 ? 0 : value, note: finalNote);
    }

    _habits[idx] = habit.copyWith(entries: updatedEntries);
    notifyListeners();
    await _persist();
  }

  String exportBackupJson() {
    final payload = {
      'app': 'HabitGrid',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': _settings.toJson(),
      'habits': _habits.map((h) => h.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato de respaldo JSON inválido.');
    }
    final rawHabits = decoded['habits'];
    if (rawHabits is! List) {
      throw const FormatException('El respaldo no contiene una lista de hábitos.');
    }
    final importedHabits = rawHabits
        .whereType<Map<String, dynamic>>()
        .map(Habit.fromJson)
        .toList();

    if (decoded['settings'] is Map<String, dynamic>) {
      _settings = AppSettings.fromJson(
        decoded['settings'] as Map<String, dynamic>,
      );
    }

    _habits = importedHabits;
    _selectedCategory = null;
    notifyListeners();
    await NativeBridge.setPinnedHabitId(_settings.widgetHabitId);
    await _persist();
    return importedHabits.length;
  }
}

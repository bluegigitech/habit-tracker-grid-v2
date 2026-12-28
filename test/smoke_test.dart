import 'package:flutter_test/flutter_test.dart';
import 'package:habit_grid/models/habit.dart';
import 'package:habit_grid/utils/date_utils.dart';
import 'package:habit_grid/utils/streak_calculator.dart';

void main() {
  test('Cálculo de racha diaria y serialización JSON', () {
    final today = HabitDateUtils.today();
    final yesterday = HabitDateUtils.addDays(today, -1);
    final twoDaysAgo = HabitDateUtils.addDays(today, -2);

    final habit = Habit(
      id: 'h1',
      name: 'Leer 20 min',
      createdAt: twoDaysAgo,
      entries: {
        HabitDateUtils.toKey(twoDaysAgo): const DayEntry(value: 1),
        HabitDateUtils.toKey(yesterday): const DayEntry(value: 1),
        HabitDateUtils.toKey(today): const DayEntry(value: 1),
      },
      reminderEnabled: true,
      reminderHour: 20,
      reminderMinute: 30,
      reminderWeekdays: const [1, 2, 3, 4, 5],
    );

    final stats = StreakCalculator.compute(habit, referenceDate: today);
    expect(stats.currentStreak, 3);
    expect(stats.bestStreak, 3);
    expect(stats.totalCompletions, 3);

    final decoded = Habit.fromJson(habit.toJson());
    expect(decoded.name, 'Leer 20 min');
    expect(decoded.entries.length, 3);
    expect(decoded.reminderEnabled, true);
    expect(decoded.reminderHour, 20);
    expect(decoded.reminderMinute, 30);
    expect(decoded.reminderWeekdays, [1, 2, 3, 4, 5]);
    expect(decoded.formattedReminderTime, '20:30');
  });

  test('Compatibilidad con respaldos v1 (sin campos de recordatorio)', () {
    final legacy = Habit.fromJson({
      'id': 'legacy-1',
      'name': 'Tomar agua',
      'createdAt': '2026-01-01',
      'entries': {},
    });
    expect(legacy.reminderEnabled, false);
    expect(legacy.reminderHour, 9);
    expect(legacy.reminderMinute, 0);
    expect(legacy.reminderWeekdays.length, 7);

    final s = AppSettings.fromJson({
      'themeChoice': 'amoled',
      'weekStartsOnMonday': true,
    });
    expect(s.widgetHabitId, isNull);
    final s2 = s.copyWith(widgetHabitId: 'legacy-1');
    expect(AppSettings.fromJson(s2.toJson()).widgetHabitId, 'legacy-1');
    expect(s2.copyWith(clearWidgetHabitId: true).widgetHabitId, isNull);
  });

  test('Cálculo de hábito tipo Quit (días limpios)', () {
    final today = HabitDateUtils.today();
    final start = HabitDateUtils.addDays(today, -4);

    final quitHabit = Habit(
      id: 'q1',
      name: 'Sin azúcar',
      type: HabitType.quit,
      createdAt: start,
      entries: {},
    );

    final stats = StreakCalculator.compute(quitHabit, referenceDate: today);
    expect(stats.currentStreak, 5);
    expect(stats.totalCompletions, 5);
  });
}

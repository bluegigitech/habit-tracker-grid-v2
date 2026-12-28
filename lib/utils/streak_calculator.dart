import '../models/habit.dart';
import 'date_utils.dart';

class HabitStats {
  final int currentStreak;
  final int bestStreak;
  final int totalCompletions;
  final double consistencyRate;
  final int currentPeriodCount;
  final int currentPeriodTarget;
  final String streakUnitLabel;

  const HabitStats({
    required this.currentStreak,
    required this.bestStreak,
    required this.totalCompletions,
    required this.consistencyRate,
    required this.currentPeriodCount,
    required this.currentPeriodTarget,
    required this.streakUnitLabel,
  });
}

class StreakCalculator {
  static HabitStats compute(
    Habit habit, {
    bool weekStartsOnMonday = true,
    DateTime? referenceDate,
  }) {
    final today = HabitDateUtils.dateOnly(referenceDate ?? HabitDateUtils.today());

    DateTime earliest = HabitDateUtils.dateOnly(habit.createdAt);
    for (final key in habit.entries.keys) {
      final d = HabitDateUtils.fromKey(key);
      if (d.isBefore(earliest)) earliest = d;
    }
    if (earliest.isAfter(today)) earliest = today;

    int totalCompletions = 0;
    final totalDaysSpan = HabitDateUtils.daysBetween(earliest, today);
    for (int i = 0; i <= totalDaysSpan; i++) {
      final d = HabitDateUtils.addDays(earliest, i);
      if (habit.isCompletedOn(d)) {
        totalCompletions++;
      }
    }

    final thirtyAgo = HabitDateUtils.addDays(today, -29);
    final consistencyStart = earliest.isAfter(thirtyAgo) ? earliest : thirtyAgo;
    int activeDaysInWindow = 0;
    int completedInWindow = 0;
    final windowSpan = HabitDateUtils.daysBetween(consistencyStart, today);
    for (int i = 0; i <= windowSpan; i++) {
      final d = HabitDateUtils.addDays(consistencyStart, i);
      if (habit.type == HabitType.quit || habit.isActiveWeekday(d)) {
        activeDaysInWindow++;
        if (habit.isCompletedOn(d)) completedInWindow++;
      }
    }
    final consistencyRate = activeDaysInWindow == 0
        ? 0.0
        : (completedInWindow / activeDaysInWindow) * 100.0;

    if (habit.goalPeriod == GoalPeriod.weekly && habit.type != HabitType.quit) {
      return _computeWeekly(
        habit,
        earliest,
        today,
        totalCompletions,
        consistencyRate,
        weekStartsOnMonday,
      );
    }

    if (habit.goalPeriod == GoalPeriod.monthly && habit.type != HabitType.quit) {
      return _computeMonthly(
        habit,
        earliest,
        today,
        totalCompletions,
        consistencyRate,
      );
    }

    return _computeDaily(
      habit,
      earliest,
      today,
      totalCompletions,
      consistencyRate,
    );
  }

  static HabitStats _computeDaily(
    Habit habit,
    DateTime earliest,
    DateTime today,
    int totalCompletions,
    double consistencyRate,
  ) {
    int current = 0;
    DateTime cursor = today;

    if (!habit.isCompletedOn(today)) {
      if (habit.type == HabitType.quit && habit.isSlipOn(today)) {
        current = 0;
        cursor = HabitDateUtils.addDays(earliest, -1);
      } else {
        cursor = HabitDateUtils.addDays(today, -1);
      }
    }

    while (!cursor.isBefore(earliest)) {
      if (habit.type != HabitType.quit && !habit.isActiveWeekday(cursor)) {
        cursor = HabitDateUtils.addDays(cursor, -1);
        continue;
      }
      if (habit.isCompletedOn(cursor)) {
        current++;
        cursor = HabitDateUtils.addDays(cursor, -1);
      } else {
        break;
      }
    }

    int best = 0;
    int running = 0;
    final span = HabitDateUtils.daysBetween(earliest, today);
    for (int i = 0; i <= span; i++) {
      final d = HabitDateUtils.addDays(earliest, i);
      if (habit.type != HabitType.quit && !habit.isActiveWeekday(d)) {
        continue;
      }
      if (habit.isCompletedOn(d)) {
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
    }

    return HabitStats(
      currentStreak: current,
      bestStreak: best,
      totalCompletions: totalCompletions,
      consistencyRate: consistencyRate,
      currentPeriodCount: habit.isCompletedOn(today) ? 1 : 0,
      currentPeriodTarget: 1,
      streakUnitLabel: 'días',
    );
  }

  static HabitStats _computeWeekly(
    Habit habit,
    DateTime earliest,
    DateTime today,
    int totalCompletions,
    double consistencyRate,
    bool weekStartsOnMonday,
  ) {
    final target = habit.periodTarget.clamp(1, 7);
    final currentWeekStart = HabitDateUtils.startOfWeek(
      today,
      weekStartsOnMonday: weekStartsOnMonday,
    );
    final firstWeekStart = HabitDateUtils.startOfWeek(
      earliest,
      weekStartsOnMonday: weekStartsOnMonday,
    );

    int countWeek(DateTime weekStart) {
      int c = 0;
      for (int i = 0; i < 7; i++) {
        final d = HabitDateUtils.addDays(weekStart, i);
        if (!d.isAfter(today) && habit.isCompletedOn(d)) c++;
      }
      return c;
    }

    final thisWeekCount = countWeek(currentWeekStart);

    int current = 0;
    DateTime wCursor = currentWeekStart;
    if (thisWeekCount >= target) {
      current++;
    }
    wCursor = HabitDateUtils.addDays(wCursor, -7);
    while (!wCursor.isBefore(firstWeekStart)) {
      if (countWeek(wCursor) >= target) {
        current++;
        wCursor = HabitDateUtils.addDays(wCursor, -7);
      } else {
        break;
      }
    }

    int best = 0;
    int running = 0;
    DateTime scan = firstWeekStart;
    while (!scan.isAfter(currentWeekStart)) {
      if (countWeek(scan) >= target) {
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
      scan = HabitDateUtils.addDays(scan, 7);
    }

    return HabitStats(
      currentStreak: current,
      bestStreak: best,
      totalCompletions: totalCompletions,
      consistencyRate: consistencyRate,
      currentPeriodCount: thisWeekCount,
      currentPeriodTarget: target,
      streakUnitLabel: 'sem.',
    );
  }

  static HabitStats _computeMonthly(
    Habit habit,
    DateTime earliest,
    DateTime today,
    int totalCompletions,
    double consistencyRate,
  ) {
    final target = habit.periodTarget.clamp(1, 31);

    int countMonth(int year, int month) {
      final totalDays = HabitDateUtils.daysInMonth(year, month);
      int c = 0;
      for (int day = 1; day <= totalDays; day++) {
        final d = DateTime(year, month, day);
        if (!d.isAfter(today) && habit.isCompletedOn(d)) c++;
      }
      return c;
    }

    final thisMonthCount = countMonth(today.year, today.month);

    int current = 0;
    int y = today.year;
    int m = today.month;
    if (thisMonthCount >= target) {
      current++;
    }
    m--;
    if (m == 0) {
      m = 12;
      y--;
    }

    while (y > earliest.year || (y == earliest.year && m >= earliest.month)) {
      if (countMonth(y, m) >= target) {
        current++;
        m--;
        if (m == 0) {
          m = 12;
          y--;
        }
      } else {
        break;
      }
    }

    int best = 0;
    int running = 0;
    int sy = earliest.year;
    int sm = earliest.month;
    while (sy < today.year || (sy == today.year && sm <= today.month)) {
      if (countMonth(sy, sm) >= target) {
        running++;
        if (running > best) best = running;
      } else {
        running = 0;
      }
      sm++;
      if (sm == 13) {
        sm = 1;
        sy++;
      }
    }

    return HabitStats(
      currentStreak: current,
      bestStreak: best,
      totalCompletions: totalCompletions,
      consistencyRate: consistencyRate,
      currentPeriodCount: thisMonthCount,
      currentPeriodTarget: target,
      streakUnitLabel: 'meses',
    );
  }

  static List<MonthlyDataPoint> monthlyCompletions(
    Habit habit, {
    int monthsCount = 6,
  }) {
    final today = HabitDateUtils.today();
    final result = <MonthlyDataPoint>[];
    for (int offset = monthsCount - 1; offset >= 0; offset--) {
      final targetDate = DateTime(today.year, today.month - offset, 1);
      final daysCount = HabitDateUtils.daysInMonth(
        targetDate.year,
        targetDate.month,
      );
      int completed = 0;
      for (int d = 1; d <= daysCount; d++) {
        final date = DateTime(targetDate.year, targetDate.month, d);
        if (!date.isAfter(today) && habit.isCompletedOn(date)) {
          completed++;
        }
      }
      result.add(MonthlyDataPoint(
        label: HabitDateUtils.shortMonthNames[targetDate.month - 1],
        count: completed,
        maxDays: daysCount,
      ));
    }
    return result;
  }
}

class MonthlyDataPoint {
  final String label;
  final int count;
  final int maxDays;

  const MonthlyDataPoint({
    required this.label,
    required this.count,
    required this.maxDays,
  });
}

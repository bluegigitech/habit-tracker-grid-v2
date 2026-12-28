import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../utils/date_utils.dart';
import '../utils/streak_calculator.dart';
import 'heatmap_grid.dart';

class HabitGridCard extends StatelessWidget {
  final Habit habit;
  final bool weekStartsOnMonday;
  final VoidCallback onTapCard;
  final VoidCallback onQuickAction;
  final VoidCallback? onLongPressAction;

  const HabitGridCard({
    super.key,
    required this.habit,
    required this.weekStartsOnMonday,
    required this.onTapCard,
    required this.onQuickAction,
    this.onLongPressAction,
  });

  String _formatValue(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString();
    return val.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final today = HabitDateUtils.today();
    final isDoneToday = habit.isCompletedOn(today);
    final isSlipToday = habit.isSlipOn(today);
    final accent = Color(habit.colorValue);
    final stats = StreakCalculator.compute(
      habit,
      weekStartsOnMonday: weekStartsOnMonday,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).colorScheme.surfaceContainerLow;

    String subtitleText = habit.description;
    if (habit.type == HabitType.count || habit.type == HabitType.measure) {
      final todayVal = _formatValue(habit.valueForDate(today));
      final goalVal = _formatValue(habit.dailyGoal);
      final unitSuffix = habit.unit.isNotEmpty ? ' ${habit.unit}' : '';
      final progressStr = '$todayVal / $goalVal$unitSuffix hoy';
      subtitleText = subtitleText.isEmpty ? progressStr : '$progressStr · $subtitleText';
    } else if (habit.type == HabitType.quit) {
      final status = isSlipToday ? 'Recaída registrada hoy' : 'Día limpio';
      subtitleText = subtitleText.isEmpty ? status : '$status · $subtitleText';
    } else if (habit.goalPeriod != GoalPeriod.daily) {
      final periodStr = habit.goalPeriod == GoalPeriod.weekly ? 'esta semana' : 'este mes';
      final progressStr = '${stats.currentPeriodCount}/${stats.currentPeriodTarget} $periodStr';
      subtitleText = subtitleText.isEmpty ? progressStr : '$progressStr · $subtitleText';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(15),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTapCard,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withAlpha(38),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      habit.emoji,
                      style: const TextStyle(fontSize: 21),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                habit.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (habit.reminderEnabled)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withAlpha(18)
                                      : Colors.black.withAlpha(12),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.notifications_active_outlined,
                                      size: 11,
                                      color: isDark ? Colors.white70 : Colors.black54,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      habit.formattedReminderTime,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white70 : Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (stats.currentStreak > 0)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withAlpha(32),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '🔥 ${stats.currentStreak} ${stats.streakUnitLabel}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (subtitleText.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: onQuickAction,
                    onLongPress: onLongPressAction,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: habit.type == HabitType.quit
                            ? (isSlipToday
                                ? Colors.redAccent
                                : accent.withAlpha(35))
                            : (isDoneToday ? accent : accent.withAlpha(32)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: habit.type == HabitType.quit && isSlipToday
                              ? Colors.redAccent
                              : accent.withAlpha(isDoneToday ? 255 : 90),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        habit.type == HabitType.quit
                            ? (isSlipToday ? Icons.close_rounded : Icons.shield_outlined)
                            : (isDoneToday
                                ? Icons.check_rounded
                                : (habit.type == HabitType.count
                                    ? Icons.add_rounded
                                    : Icons.check_rounded)),
                        color: habit.type == HabitType.quit
                            ? (isSlipToday ? Colors.white : accent)
                            : (isDoneToday ? Colors.white : accent),
                        size: 23,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              HeatmapGrid(
                habit: habit,
                weekStartsOnMonday: weekStartsOnMonday,
                weeks: 26,
                cellSize: 11.0,
                spacing: 3.0,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HabitCompactCard extends StatelessWidget {
  final Habit habit;
  final bool weekStartsOnMonday;
  final VoidCallback onTapCard;
  final ValueChanged<DateTime> onTapDay;

  const HabitCompactCard({
    super.key,
    required this.habit,
    required this.weekStartsOnMonday,
    required this.onTapCard,
    required this.onTapDay,
  });

  @override
  Widget build(BuildContext context) {
    final today = HabitDateUtils.today();
    final accent = Color(habit.colorValue);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Theme.of(context).colorScheme.surfaceContainerLow;
    final stats = StreakCalculator.compute(
      habit,
      weekStartsOnMonday: weekStartsOnMonday,
    );

    final days = List.generate(7, (i) => HabitDateUtils.addDays(today, -(6 - i)));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(15),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTapCard,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Text(habit.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      habit.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (habit.reminderEnabled) ...[
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 13,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      habit.formattedReminderTime,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    '🔥 ${stats.currentStreak}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: days.map((date) {
                  final completed = habit.isCompletedOn(date);
                  final slip = habit.isSlipOn(date);
                  final isToday = HabitDateUtils.isSameDay(date, today);
                  final weekdayLabel = HabitDateUtils
                      .shortWeekdaysMonFirst[date.weekday - 1];

                  return GestureDetector(
                    onTap: () => onTapDay(date),
                    child: Column(
                      children: [
                        Text(
                          weekdayLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                            color: isToday
                                ? accent
                                : (isDark ? Colors.white54 : Colors.black54),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: slip
                                ? Colors.redAccent
                                : (completed
                                    ? accent
                                    : (isDark
                                        ? Colors.white.withAlpha(18)
                                        : Colors.black.withAlpha(14))),
                            borderRadius: BorderRadius.circular(9),
                            border: isToday
                                ? Border.all(
                                    color: isDark ? Colors.white70 : Colors.black54,
                                    width: 1.2,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${date.day}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: (completed || slip)
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../utils/date_utils.dart';

class HeatmapGrid extends StatefulWidget {
  final Habit habit;
  final bool weekStartsOnMonday;
  final int weeks;
  final double cellSize;
  final double spacing;
  final ValueChanged<DateTime>? onDayTap;

  const HeatmapGrid({
    super.key,
    required this.habit,
    this.weekStartsOnMonday = true,
    this.weeks = 52,
    this.cellSize = 11.5,
    this.spacing = 3.0,
    this.onDayTap,
  });

  @override
  State<HeatmapGrid> createState() => _HeatmapGridState();
}

class _HeatmapGridState extends State<HeatmapGrid> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = HabitDateUtils.today();
    final currentWeekStart = HabitDateUtils.startOfWeek(
      today,
      weekStartsOnMonday: widget.weekStartsOnMonday,
    );
    final gridStart = HabitDateUtils.addDays(
      currentWeekStart,
      -(widget.weeks - 1) * 7,
    );

    final baseColor = Color(widget.habit.colorValue);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emptyColor = isDark
        ? Colors.white.withAlpha(18)
        : Colors.black.withAlpha(16);
    final slipColor = Colors.redAccent.withAlpha(200);

    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(widget.weeks, (weekIndex) {
          final weekStart = HabitDateUtils.addDays(gridStart, weekIndex * 7);
          return Padding(
            padding: EdgeInsets.only(
              right: weekIndex == widget.weeks - 1 ? 0 : widget.spacing,
            ),
            child: Column(
              children: List.generate(7, (dayIndex) {
                final date = HabitDateUtils.addDays(weekStart, dayIndex);
                final isFuture = date.isAfter(today);
                final isToday = HabitDateUtils.isSameDay(date, today);
                final isFreeDay = widget.habit.type != HabitType.quit &&
                    !widget.habit.isActiveWeekday(date);
                final isSlip = widget.habit.isSlipOn(date);
                final progress = isFuture ? 0.0 : widget.habit.progressForDate(date);

                Color tileColor;
                if (isFuture) {
                  tileColor = emptyColor.withAlpha(isDark ? 9 : 8);
                } else if (isSlip) {
                  tileColor = slipColor;
                } else if (progress <= 0) {
                  tileColor = emptyColor;
                } else if (progress < 0.35) {
                  tileColor = baseColor.withAlpha(90);
                } else if (progress < 0.70) {
                  tileColor = baseColor.withAlpha(155);
                } else if (progress < 1.0) {
                  tileColor = baseColor.withAlpha(205);
                } else {
                  tileColor = baseColor;
                }

                Widget cell = Container(
                  width: widget.cellSize,
                  height: widget.cellSize,
                  margin: EdgeInsets.only(
                    bottom: dayIndex == 6 ? 0 : widget.spacing,
                  ),
                  decoration: BoxDecoration(
                    color: tileColor,
                    borderRadius: BorderRadius.circular(3.0),
                    border: isToday
                        ? Border.all(
                            color: isDark ? Colors.white70 : Colors.black54,
                            width: 1.1,
                          )
                        : null,
                  ),
                  child: (isFreeDay && !isFuture && progress <= 0)
                      ? Center(
                          child: Container(
                            width: 2.5,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withAlpha(50)
                                  : Colors.black.withAlpha(45),
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                );

                if (widget.onDayTap != null && !isFuture) {
                  cell = GestureDetector(
                    onTap: () => widget.onDayTap!(date),
                    child: cell,
                  );
                }
                return cell;
              }),
            ),
          );
        }),
      ),
    );
  }
}

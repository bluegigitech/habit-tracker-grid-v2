import 'package:flutter/material.dart';
import '../utils/streak_calculator.dart';

class MonthlyBarChart extends StatelessWidget {
  final List<MonthlyDataPoint> points;
  final Color color;

  const MonthlyBarChart({
    super.key,
    required this.points,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxVal = points.fold<int>(
      1,
      (prev, e) => e.count > prev ? e.count : prev,
    );

    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((p) {
          final ratio = maxVal == 0 ? 0.0 : (p.count / maxVal).clamp(0.0, 1.0);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${p.count}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: ratio == 0 ? 0.05 : ratio,
                        widthFactor: 0.72,
                        child: Container(
                          decoration: BoxDecoration(
                            color: p.count == 0
                                ? (isDark
                                    ? Colors.white.withAlpha(20)
                                    : Colors.black.withAlpha(18))
                                : color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

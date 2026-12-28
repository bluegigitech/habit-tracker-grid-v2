class HabitDateUtils {
  static const List<String> shortWeekdaysMonFirst = [
    'L', 'M', 'X', 'J', 'V', 'S', 'D'
  ];

  static const List<String> shortWeekdaysSunFirst = [
    'D', 'L', 'M', 'X', 'V', 'S'
  ];

  static const List<String> monthNames = [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ];

  static const List<String> shortMonthNames = [
    'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
    'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
  ];

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime today() => dateOnly(DateTime.now());

  static String toKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static DateTime fromKey(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static DateTime addDays(DateTime d, int days) {
    return DateTime(d.year, d.month, d.day + days);
  }

  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String formatReadable(DateTime d) {
    return '${d.day} de ${monthNames[d.month - 1]} de ${d.year}';
  }

  static String formatMonthYear(DateTime d) {
    return '${monthNames[d.month - 1]} ${d.year}';
  }

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static DateTime startOfWeek(DateTime d, {bool weekStartsOnMonday = true}) {
    final normalized = dateOnly(d);
    if (weekStartsOnMonday) {
      return addDays(normalized, -(normalized.weekday - 1));
    } else {
      final offset = normalized.weekday % 7;
      return addDays(normalized, -offset);
    }
  }
}

import '../utils/date_utils.dart';

enum HabitType {
  boolean,
  count,
  measure,
  quit,
}

enum GoalPeriod {
  daily,
  weekly,
  monthly,
}

enum AppThemeChoice {
  system,
  light,
  dark,
  amoled,
}

enum DashboardViewMode {
  grid,
  compact,
  monthly,
}

enum CompletedFilterMode {
  keepInPlace,
  moveToBottom,
  hideCompleted,
}

class DayEntry {
  final double value;
  final String note;

  const DayEntry({
    required this.value,
    this.note = '',
  });

  DayEntry copyWith({double? value, String? note}) {
    return DayEntry(
      value: value ?? this.value,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'value': value,
        'note': note,
      };

  factory DayEntry.fromJson(Map<String, dynamic> json) {
    return DayEntry(
      value: (json['value'] as num?)?.toDouble() ?? 0.0,
      note: (json['note'] as String?) ?? '',
    );
  }
}

class Habit {
  final String id;
  final String name;
  final String description;
  final String emoji;
  final int colorValue;
  final HabitType type;
  final double dailyGoal;
  final String unit;
  final GoalPeriod goalPeriod;
  final int periodTarget;
  final List<int> activeWeekdays;
  final List<String> categories;
  final DateTime createdAt;
  final bool archived;
  final int orderIndex;
  final Map<String, DayEntry> entries;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final List<int> reminderWeekdays;

  const Habit({
    required this.id,
    required this.name,
    this.description = '',
    this.emoji = '🔥',
    this.colorValue = 0xFF22C55E,
    this.type = HabitType.boolean,
    this.dailyGoal = 1.0,
    this.unit = '',
    this.goalPeriod = GoalPeriod.daily,
    this.periodTarget = 1,
    this.activeWeekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.categories = const [],
    required this.createdAt,
    this.archived = false,
    this.orderIndex = 0,
    this.entries = const {},
    this.reminderEnabled = false,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.reminderWeekdays = const [1, 2, 3, 4, 5, 6, 7],
  });

  String get formattedReminderTime {
    final h = reminderHour.clamp(0, 23).toString().padLeft(2, '0');
    final m = reminderMinute.clamp(0, 59).toString().padLeft(2, '0');
    return '$h:$m';
  }

  bool isActiveWeekday(DateTime date) {
    return activeWeekdays.contains(date.weekday);
  }

  double valueForDate(DateTime date) {
    final entry = entries[HabitDateUtils.toKey(date)];
    return entry?.value ?? 0.0;
  }

  String noteForDate(DateTime date) {
    final entry = entries[HabitDateUtils.toKey(date)];
    return entry?.note ?? '';
  }

  bool isCompletedOn(DateTime date) {
    final d = HabitDateUtils.dateOnly(date);
    final key = HabitDateUtils.toKey(d);
    final entry = entries[key];
    final val = entry?.value ?? 0.0;

    if (type == HabitType.quit) {
      final start = HabitDateUtils.dateOnly(createdAt);
      final today = HabitDateUtils.today();
      if (d.isBefore(start) || d.isAfter(today)) return false;
      return val <= 0.0;
    }

    final goal = dailyGoal <= 0 ? 1.0 : dailyGoal;
    return val >= goal;
  }

  bool isSlipOn(DateTime date) {
    if (type != HabitType.quit) return false;
    return valueForDate(date) > 0.0;
  }

  double progressForDate(DateTime date) {
    if (type == HabitType.quit) {
      if (isSlipOn(date)) return 0.0;
      return isCompletedOn(date) ? 1.0 : 0.0;
    }
    final goal = dailyGoal <= 0 ? 1.0 : dailyGoal;
    final val = valueForDate(date);
    if (val <= 0) return 0.0;
    return (val / goal).clamp(0.0, 1.0);
  }

  Habit copyWith({
    String? id,
    String? name,
    String? description,
    String? emoji,
    int? colorValue,
    HabitType? type,
    double? dailyGoal,
    String? unit,
    GoalPeriod? goalPeriod,
    int? periodTarget,
    List<int>? activeWeekdays,
    List<String>? categories,
    DateTime? createdAt,
    bool? archived,
    int? orderIndex,
    Map<String, DayEntry>? entries,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    List<int>? reminderWeekdays,
  }) {
    return Habit(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      emoji: emoji ?? this.emoji,
      colorValue: colorValue ?? this.colorValue,
      type: type ?? this.type,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      unit: unit ?? this.unit,
      goalPeriod: goalPeriod ?? this.goalPeriod,
      periodTarget: periodTarget ?? this.periodTarget,
      activeWeekdays: activeWeekdays ?? this.activeWeekdays,
      categories: categories ?? this.categories,
      createdAt: createdAt ?? this.createdAt,
      archived: archived ?? this.archived,
      orderIndex: orderIndex ?? this.orderIndex,
      entries: entries ?? this.entries,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      reminderWeekdays: reminderWeekdays ?? this.reminderWeekdays,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'emoji': emoji,
        'colorValue': colorValue,
        'type': type.name,
        'dailyGoal': dailyGoal,
        'unit': unit,
        'goalPeriod': goalPeriod.name,
        'periodTarget': periodTarget,
        'activeWeekdays': activeWeekdays,
        'categories': categories,
        'createdAt': HabitDateUtils.toKey(createdAt),
        'archived': archived,
        'orderIndex': orderIndex,
        'entries': entries.map((k, v) => MapEntry(k, v.toJson())),
        'reminderEnabled': reminderEnabled,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'reminderWeekdays': reminderWeekdays,
      };

  factory Habit.fromJson(Map<String, dynamic> json) {
    final rawEntries = (json['entries'] is Map? json['entries'] as Map : const {};;
    final parsedEntries = <String, DayEntry>{};
    rawEntries.forEach((k, v) {
      if (v is Map) {
        parsedEntries[k.toString()] =
          DayEntry.fromJson(Map<String, dynamic>.from(v));
      }
    });

    final typeName = json['type'] as String? ?? HabitType.boolean.name;
    final parsedType = HabitType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => HabitType.boolean,
    );

    final periodName = json['goalPeriod'] as String? ?? GoalPeriod.daily.name;
    final parsedPeriod = GoalPeriod.values.firstWhere(
      (e) => e.name == periodName,
      orElse: () => GoalPeriod.daily,
    );

    final createdStr = json['createdAt'] as String?;
    final created = createdStr != null
        ? HabitDateUtils.fromKey(createdStr)
        : HabitDateUtils.today();

    final activeDays = (json['activeWeekdays'] as List<dynamic>?)
            ?.map((e) => (e as num).toInt())
            .where((d) => d >= 1 && d <= 7)
            .toList() ??
        const [1, 2, 3, 4, 5, 6, 7];

    final reminderDays = (json['reminderWeekdays'] as List<dynamic>?)
            ?.map((e) => (e as num).toInt())
            .where((d) => d >= 1 && d <= 7)
            .toList() ??
        List<int>.from(activeDays.isEmpty ? [1, 2, 3, 4, 5, 6, 7] : activeDays);

    return Habit(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? 'Hábito',
      description: json['description'] as String? ?? '',
      emoji: json['emoji'] as String? ?? '🔥',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF22C55E,
      type: parsedType,
      dailyGoal: (json['dailyGoal'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit'] as String? ?? '',
      goalPeriod: parsedPeriod,
      periodTarget: (json['periodTarget'] as num?)?.toInt() ?? 1,
      activeWeekdays:
          activeDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : activeDays,
      categories: (json['categories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: created,
      archived: json['archived'] as bool? ?? false,
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      entries: parsedEntries,
      reminderEnabled: json['reminderEnabled'] as bool? ?? false,
      reminderHour: ((json['reminderHour'] as num?)?.toInt() ?? 9).clamp(0, 23),
      reminderMinute:
          ((json['reminderMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      reminderWeekdays:
          reminderDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : reminderDays,
    );
  }
}

class AppSettings {
  final AppThemeChoice themeChoice;
  final bool weekStartsOnMonday;
  final DashboardViewMode viewMode;
  final CompletedFilterMode completedFilter;
  final bool showCategoryBar;
  final List<String> customCategories;
  final String? widgetHabitId;

  const AppSettings({
    this.themeChoice = AppThemeChoice.amoled,
    this.weekStartsOnMonday = true,
    this.viewMode = DashboardViewMode.grid,
    this.completedFilter = CompletedFilterMode.keepInPlace,
    this.showCategoryBar = true,
    this.customCategories = const [],
    this.widgetHabitId,
  });

  AppSettings copyWith({
    AppThemeChoice? themeChoice,
    bool? weekStartsOnMonday,
    DashboardViewMode? viewMode,
    CompletedFilterMode? completedFilter,
    bool? showCategoryBar,
    List<String>? customCategories,
    String? widgetHabitId,
    bool clearWidgetHabitId = false,
  }) {
    return AppSettings(
      themeChoice: themeChoice ?? this.themeChoice,
      weekStartsOnMonday: weekStartsOnMonday ?? this.weekStartsOnMonday,
      viewMode: viewMode ?? this.viewMode,
      completedFilter: completedFilter ?? this.completedFilter,
      showCategoryBar: showCategoryBar ?? this.showCategoryBar,
      customCategories: customCategories ?? this.customCategories,
      widgetHabitId:
          clearWidgetHabitId ? null : (widgetHabitId ?? this.widgetHabitId),
    );
  }

  Map<String, dynamic> toJson() => {
        'themeChoice': themeChoice.name,
        'weekStartsOnMonday': weekStartsOnMonday,
        'viewMode': viewMode.name,
        'completedFilter': completedFilter.name,
        'showCategoryBar': showCategoryBar,
        'customCategories': customCategories,
        'widgetHabitId': widgetHabitId,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      themeChoice: AppThemeChoice.values.firstWhere(
        (e) => e.name == json['themeChoice'],
        orElse: () => AppThemeChoice.amoled,
      ),
      weekStartsOnMonday: json['weekStartsOnMonday'] as bool? ?? true,
      viewMode: DashboardViewMode.values.firstWhere(
        (e) => e.name == json['viewMode'],
        orElse: () => DashboardViewMode.grid,
      ),
      completedFilter: CompletedFilterMode.values.firstWhere(
        (e) => e.name == json['completedFilter'],
        orElse: () => CompletedFilterMode.keepInPlace,
      ),
      showCategoryBar: json['showCategoryBar'] as bool? ?? true,
      customCategories: (json['customCategories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      widgetHabitId: json['widgetHabitId'] as String?,
    );
  }
}

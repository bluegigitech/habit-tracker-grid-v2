package com.habitgrid.habit_grid

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import kotlin.math.max
import kotlin.math.min

data class NativeHabit(
    val id: String,
    val name: String,
    val emoji: String,
    val colorValue: Int,
    val type: String,
    val dailyGoal: Double,
    val goalPeriod: String,
    val periodTarget: Int,
    val activeWeekdays: Set<Int>,
    val createdAt: String,
    val archived: Boolean,
    val orderIndex: Int,
    val entries: Map<String, Double>,
    val notes: Map<String, String>,
    val reminderEnabled: Boolean,
    val reminderHour: Int,
    val reminderMinute: Int,
    val reminderWeekdays: Set<Int>
) {
    fun isActiveWeekday(cal: Calendar): Boolean {
        return activeWeekdays.contains(HabitNativeStore.isoWeekday(cal))
    }

    fun valueForDate(cal: Calendar): Double {
        return entries[HabitNativeStore.toKey(cal)] ?: 0.0
    }

    fun isSlipOn(cal: Calendar): Boolean {
        return type == "quit" && valueForDate(cal) > 0.0
    }

    fun isCompletedOn(cal: Calendar): Boolean {
        val day = HabitNativeStore.dateOnly(cal)
        val value = valueForDate(day)
        if (type == "quit") {
            val start = HabitNativeStore.fromKey(createdAt)
            val today = HabitNativeStore.today()
            if (HabitNativeStore.daysBetween(start, day) < 0) return false
            if (HabitNativeStore.daysBetween(day, today) < 0) return false
            return value <= 0.0
        }
        val goal = if (dailyGoal <= 0.0) 1.0 else dailyGoal
        return value >= goal
    }

    fun progressForDate(cal: Calendar): Float {
        if (type == "quit") {
            if (isSlipOn(cal)) return 0f
            return if (isCompletedOn(cal)) 1f else 0f
        }
        val goal = if (dailyGoal <= 0.0) 1.0 else dailyGoal
        val value = valueForDate(cal)
        if (value <= 0.0) return 0f
        return min(1.0, max(0.0, value / goal)).toFloat()
    }
}

data class NativeStreak(val count: Int, val unitLabel: String)

object HabitNativeStore {
    private const val PREFS = "HabitGridNativeStore"
    private const val KEY_HABITS = "habits_json"
    private const val KEY_SETTINGS = "settings_json"
    private const val KEY_DIRTY = "dirty_from_widget"
    private const val KEY_PINNED_ID = "pinned_habit_id"
    private const val KEY_TODAY_PAGE = "today_widget_page"
    private const val KEY_SCHEDULED_CODES = "scheduled_codes"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun saveFromFlutter(context: Context, habitsJson: String, settingsJson: String) {
        val p = prefs(context)
        val editor = p.edit()
            .putString(KEY_HABITS, habitsJson)
            .putString(KEY_SETTINGS, settingsJson)
            .putBoolean(KEY_DIRTY, false)

        try {
            val s = JSONObject(settingsJson)
            if (s.has("widgetHabitId") && !s.isNull("widgetHabitId")) {
                val id = s.optString("widgetHabitId", "")
                if (id.isNotEmpty()) editor.putString(KEY_PINNED_ID, id)
            }
        } catch (_: Exception) {
        }
        editor.commit()
    }

    fun consumeDirtyHabitsJson(context: Context): String? {
        val p = prefs(context)
        if (!p.getBoolean(KEY_DIRTY, false)) return null
        val raw = p.getString(KEY_HABITS, null)
        p.edit().putBoolean(KEY_DIRTY, false).commit()
        return raw
    }

    fun getHabitsJson(context: Context): String {
        return prefs(context).getString(KEY_HABITS, "[]") ?: "[]"
    }

    fun weekStartsOnMonday(context: Context): Boolean {
        val raw = prefs(context).getString(KEY_SETTINGS, null) ?: return true
        return try {
            JSONObject(raw).optBoolean("weekStartsOnMonday", true)
        } catch (_: Exception) {
            true
        }
    }

    fun getPinnedHabitId(context: Context): String? {
        val value = prefs(context).getString(KEY_PINNED_ID, null)
        return if (value.isNullOrEmpty()) null else value
    }

    fun setPinnedHabitId(context: Context, habitId: String?) {
        val editor = prefs(context).edit()
        if (habitId.isNullOrEmpty()) {
            editor.remove(KEY_PINNED_ID)
        } else {
            editor.putString(KEY_PINNED_ID, habitId)
        }
        editor.commit()
    }

    fun getTodayPage(context: Context): Int {
        return max(0, prefs(context).getInt(KEY_TODAY_PAGE, 0))
    }

    fun setTodayPage(context: Context, page: Int) {
        prefs(context).edit().putInt(KEY_TODAY_PAGE, max(0, page)).commit()
    }

    fun getScheduledCodes(context: Context): Set<Int> {
        val raw = prefs(context).getStringSet(KEY_SCHEDULED_CODES, emptySet()) ?: emptySet()
        return raw.mapNotNull { it.toIntOrNull() }.toSet()
    }

    fun saveScheduledCodes(context: Context, codes: Set<Int>) {
        prefs(context).edit()
            .putStringSet(KEY_SCHEDULED_CODES, codes.map { it.toString() }.toSet())
            .commit()
    }

    fun loadActiveHabits(context: Context): List<NativeHabit> {
        val list = mutableListOf<NativeHabit>()
        val raw = getHabitsJson(context)
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                if (o.optBoolean("archived", false)) continue

                val entries = mutableMapOf<String, Double>()
                val notes = mutableMapOf<String, String>()
                val entriesObj = o.optJSONObject("entries")
                if (entriesObj != null) {
                    val keys = entriesObj.keys()
                    while (keys.hasNext()) {
                        val k = keys.next()
                        val entry = entriesObj.optJSONObject(k) ?: continue
                        entries[k] = entry.optDouble("value", 0.0)
                        notes[k] = entry.optString("note", "")
                    }
                }

                val activeDays = parseDays(o.optJSONArray("activeWeekdays"))
                val reminderDays = parseDays(o.optJSONArray("reminderWeekdays"), activeDays)

                list.add(
                    NativeHabit(
                        id = o.optString("id"),
                        name = o.optString("name", "Hábito"),
                        emoji = o.optString("emoji", "🔥"),
                        colorValue = o.optLong("colorValue", 0xFF22C55EL).toInt(),
                        type = o.optString("type", "boolean"),
                        dailyGoal = o.optDouble("dailyGoal", 1.0),
                        goalPeriod = o.optString("goalPeriod", "daily"),
                        periodTarget = o.optInt("periodTarget", 1),
                        activeWeekdays = activeDays,
                        createdAt = o.optString("createdAt", toKey(today())),
                        archived = false,
                        orderIndex = o.optInt("orderIndex", i),
                        entries = entries,
                        notes = notes,
                        reminderEnabled = o.optBoolean("reminderEnabled", false),
                        reminderHour = o.optInt("reminderHour", 9).coerceIn(0, 23),
                        reminderMinute = o.optInt("reminderMinute", 0).coerceIn(0, 59),
                        reminderWeekdays = reminderDays
                    )
                )
            }
        } catch (_: Exception) {
        }
        return list.sortedBy { it.orderIndex }
    }

    private fun parseDays(
        arr: JSONArray?,
        fallback: Set<Int> = setOf(1, 2, 3, 4, 5, 6, 7)
    ): Set<Int> {
        if (arr == null || arr.length() == 0) return fallback
        val result = mutableSetOf<Int>()
        for (i in 0 until arr.length()) {
            val d = arr.optInt(i, -1)
            if (d in 1..7) result.add(d)
        }
        return if (result.isEmpty()) fallback else result
    }

    fun findHabitById(context: Context, habitId: String): NativeHabit? {
        return loadActiveHabits(context).firstOrNull { it.id == habitId }
    }

    fun resolveHeatmapHabit(context: Context): Pair<NativeHabit?, Int> {
        val habits = loadActiveHabits(context)
        if (habits.isEmpty()) return Pair(null, 0)
        val pinned = getPinnedHabitId(context)
        val idx = if (pinned != null) habits.indexOfFirst { it.id == pinned } else -1
        val finalIdx = if (idx >= 0) idx else 0
        return Pair(habits[finalIdx], habits.size)
    }

    fun cycleHeatmapHabit(context: Context, delta: Int) {
        val habits = loadActiveHabits(context)
        if (habits.isEmpty()) return
        val pinned = getPinnedHabitId(context)
        val currentIdx = if (pinned != null) habits.indexOfFirst { it.id == pinned } else 0
        val safeIdx = if (currentIdx >= 0) currentIdx else 0
        val nextIdx = (safeIdx + delta % habits.size + habits.size) % habits.size
        setPinnedHabitId(context, habits[nextIdx].id)
    }

    fun quickTapHabitToday(context: Context, habitId: String) {
        mutateTodayValue(context, habitId) { type, current, goal ->
            when (type) {
                "boolean", "quit" -> if (current > 0.0) 0.0 else 1.0
                "count" -> if (current >= goal) 0.0 else current + 1.0
                else -> if (current >= goal) 0.0 else goal
            }
        }
    }

    fun markDoneFromNotification(context: Context, habitId: String) {
        mutateTodayValue(context, habitId) { type, current, goal ->
            if (type == "quit") current else max(current, goal)
        }
    }

    private fun mutateTodayValue(
        context: Context,
        habitId: String,
        transform: (type: String, current: Double, goal: Double) -> Double
    ) {
        val raw = getHabitsJson(context)
        val todayKey = toKey(today())
        try {
            val arr = JSONArray(raw)
            var changed = false
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                if (obj.optString("id") != habitId) continue
                val type = obj.optString("type", "boolean")
                val goal = obj.optDouble("dailyGoal", 1.0).let { if (it <= 0.0) 1.0 else it }
                val entries = obj.optJSONObject("entries") ?: JSONObject().also {
                    obj.put("entries", it)
                }
                val existing = entries.optJSONObject(todayKey)
                val current = existing?.optDouble("value", 0.0) ?: 0.0
                val note = existing?.optString("note", "") ?: ""
                val nextVal = max(0.0, transform(type, current, goal))

                if (nextVal <= 0.0 && note.trim().isEmpty()) {
                    entries.remove(todayKey)
                } else {
                    val updated = JSONObject()
                    updated.put("value", nextVal)
                    updated.put("note", note)
                    entries.put(todayKey, updated)
                }
                changed = true
                break
            }
            if (changed) {
                prefs(context).edit()
                    .putString(KEY_HABITS, arr.toString())
                    .putBoolean(KEY_DIRTY, true)
                    .commit()
            }
        } catch (_: Exception) {
        }
    }

    fun computeStreak(habit: NativeHabit, weekStartsMon: Boolean): NativeStreak {
        val today = today()
        var earliest = fromKey(habit.createdAt)
        for (k in habit.entries.keys) {
            val d = fromKey(k)
            if (daysBetween(d, earliest) > 0) earliest = d
        }
        if (daysBetween(today, earliest) > 0) earliest = today

        if (habit.goalPeriod == "weekly" && habit.type != "quit") {
            val target = habit.periodTarget.coerceIn(1, 7)
            val currentWeek = startOfWeek(today, weekStartsMon)
            val firstWeek = startOfWeek(earliest, weekStartsMon)

            fun countWeek(start: Calendar): Int {
                var c = 0
                for (i in 0..6) {
                    val d = addDays(start, i)
                    if (daysBetween(d, today) >= 0 && habit.isCompletedOn(d)) c++
                }
                return c
            }

            var streak = if (countWeek(currentWeek) >= target) 1 else 0
            var cursor = addDays(currentWeek, -7)
            while (daysBetween(firstWeek, cursor) >= 0) {
                if (countWeek(cursor) >= target) {
                    streak++
                    cursor = addDays(cursor, -7)
                } else {
                    break
                }
            }
            return NativeStreak(streak, "sem.")
        }

        if (habit.goalPeriod == "monthly" && habit.type != "quit") {
            val target = habit.periodTarget.coerceIn(1, 31)
            fun countMonth(year: Int, month0: Int): Int {
                val cal = Calendar.getInstance()
                cal.set(year, month0, 1, 0, 0, 0)
                cal.set(Calendar.MILLISECOND, 0)
                val maxDay = cal.getActualMaximum(Calendar.DAY_OF_MONTH)
                var c = 0
                for (day in 1..maxDay) {
                    cal.set(year, month0, day, 0, 0, 0)
                    if (daysBetween(cal, today) >= 0 && habit.isCompletedOn(cal)) c++
                }
                return c
            }

            var y = today.get(Calendar.YEAR)
            var m = today.get(Calendar.MONTH)
            var streak = if (countMonth(y, m) >= target) 1 else 0
            m--
            if (m < 0) {
                m = 11
                y--
            }
            val ey = earliest.get(Calendar.YEAR)
            val em = earliest.get(Calendar.MONTH)
            while (y > ey || (y == ey && m >= em)) {
                if (countMonth(y, m) >= target) {
                    streak++
                    m--
                    if (m < 0) {
                        m = 11
                        y--
                    }
                } else {
                    break
                }
            }
            return NativeStreak(streak, "meses")
        }

        var streak = 0
        var cursor = today
        if (!habit.isCompletedOn(today)) {
            if (habit.type == "quit" && habit.isSlipOn(today)) {
                return NativeStreak(0, "días")
            }
            cursor = addDays(today, -1)
        }
        while (daysBetween(earliest, cursor) >= 0) {
            if (habit.type != "quit" && !habit.isActiveWeekday(cursor)) {
                cursor = addDays(cursor, -1)
                continue
            }
            if (habit.isCompletedOn(cursor)) {
                streak++
                cursor = addDays(cursor, -1)
            } else {
                break
            }
        }
        return NativeStreak(streak, "días")
    }

    fun dateOnly(cal: Calendar): Calendar {
        return Calendar.getInstance().apply {
            timeInMillis = cal.timeInMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
    }

    fun today(): Calendar = dateOnly(Calendar.getInstance())

    fun addDays(cal: Calendar, days: Int): Calendar {
        return dateOnly(cal).apply { add(Calendar.DAY_OF_YEAR, days) }
    }

    fun startOfWeek(cal: Calendar, mondayFirst: Boolean): Calendar {
        val c = dateOnly(cal)
        val offset = if (mondayFirst) {
            -(isoWeekday(c) - 1)
        } else {
            -(c.get(Calendar.DAY_OF_WEEK) - 1)
        }
        return addDays(c, offset)
    }

    fun isoWeekday(cal: Calendar): Int {
        val dow = cal.get(Calendar.DAY_OF_WEEK)
        return if (dow == Calendar.SUNDAY) 7 else dow - 1
    }

    fun daysBetween(from: Calendar, to: Calendar): Int {
        val utc = TimeZone.getTimeZone("UTC")
        val a = Calendar.getInstance(utc).apply {
            clear()
            set(from.get(Calendar.YEAR), from.get(Calendar.MONTH), from.get(Calendar.DAY_OF_MONTH))
        }
        val b = Calendar.getInstance(utc).apply {
            clear()
            set(to.get(Calendar.YEAR), to.get(Calendar.MONTH), to.get(Calendar.DAY_OF_MONTH))
        }
        return ((b.timeInMillis - a.timeInMillis) / 86_400_000L).toInt()
    }

    fun toKey(cal: Calendar): String {
        return String.format(
            Locale.US,
            "%04d-%02d-%02d",
            cal.get(Calendar.YEAR),
            cal.get(Calendar.MONTH) + 1,
            cal.get(Calendar.DAY_OF_MONTH)
        )
    }

    fun fromKey(key: String): Calendar {
        val parts = key.split("-")
        return if (parts.size == 3) {
            Calendar.getInstance().apply {
                set(
                    parts[0].toIntOrNull() ?: 2026,
                    (parts[1].toIntOrNull() ?: 1) - 1,
                    parts[2].toIntOrNull() ?: 1,
                    0, 0, 0
                )
                set(Calendar.MILLISECOND, 0)
            }
        } else {
            today()
        }
    }
}

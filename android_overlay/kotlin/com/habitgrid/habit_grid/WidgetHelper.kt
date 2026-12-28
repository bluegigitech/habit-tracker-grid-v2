package com.habitgrid.habit_grid

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import kotlin.math.min

object WidgetUpdater {
    const val ACTION_TOGGLE_HABIT = "com.habitgrid.WIDGET_TOGGLE_HABIT"
    const val ACTION_TODAY_NEXT_PAGE = "com.habitgrid.WIDGET_TODAY_NEXT_PAGE"
    const val ACTION_HEATMAP_PREV = "com.habitgrid.WIDGET_HEATMAP_PREV"
    const val ACTION_HEATMAP_NEXT = "com.habitgrid.WIDGET_HEATMAP_NEXT"
    const val EXTRA_HABIT_ID = "widget_habit_id"

    private const val PAGE_SIZE = 5

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
    }

    private fun openAppIntent(context: Context, reqCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(context, reqCode, intent, immutableFlag())
    }

    private fun colorWithAlpha(argb: Int, alpha0to255: Int): Int {
        return Color.argb(
            alpha0to255.coerceIn(0, 255),
            Color.red(argb),
            Color.green(argb),
            Color.blue(argb)
        )
    }

    private fun renderBadgeBitmap(colorValue: Int): Bitmap {
        val size = 84
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = colorWithAlpha(colorValue, 46)
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(RectF(2f, 2f, size - 2f, size - 2f), 20f, 20f, paint)
        return bmp
    }

    private fun renderActionButtonBitmap(
        habit: NativeHabit,
        doneToday: Boolean,
        slipToday: Boolean
    ): Bitmap {
        val size = 96
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val rect = RectF(6f, 6f, size - 6f, size - 6f)

        val fillColor = when {
            habit.type == "quit" && slipToday -> Color.parseColor("#FF5252")
            habit.type == "quit" -> colorWithAlpha(habit.colorValue, 42)
            doneToday -> habit.colorValue
            else -> colorWithAlpha(habit.colorValue, 32)
        }
        val strokeColor = when {
            habit.type == "quit" && slipToday -> Color.parseColor("#FF5252")
            doneToday -> habit.colorValue
            else -> colorWithAlpha(habit.colorValue, 150)
        }

        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = fillColor
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(rect, 22f, 22f, fillPaint)

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = strokeColor
            style = Paint.Style.STROKE
            strokeWidth = 4.5f
        }
        canvas.drawRoundRect(rect, 22f, 22f, strokePaint)

        val iconColor = when {
            habit.type == "quit" && slipToday -> Color.WHITE
            habit.type == "quit" -> habit.colorValue
            doneToday -> Color.WHITE
            else -> habit.colorValue
        }
        val iconPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = iconColor
            style = Paint.Style.STROKE
            strokeWidth = 7.5f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        if (habit.type == "quit" && slipToday) {
            canvas.drawLine(34f, 34f, 62f, 62f, iconPaint)
            canvas.drawLine(62f, 34f, 34f, 62f, iconPaint)
        } else if (habit.type == "quit") {
            val shield = Path().apply {
                moveTo(48f, 25f)
                lineTo(67f, 33f)
                lineTo(65f, 52f)
                quadTo(62f, 64f, 48f, 71f)
                quadTo(34f, 64f, 31f, 52f)
                lineTo(29f, 33f)
                close()
            }
            iconPaint.strokeWidth = 6f
            canvas.drawPath(shield, iconPaint)
        } else if (!doneToday && habit.type == "count") {
            canvas.drawLine(48f, 31f, 48f, 65f, iconPaint)
            canvas.drawLine(31f, 48f, 65f, 48f, iconPaint)
        } else {
            val check = Path().apply {
                moveTo(30f, 50f)
                lineTo(43f, 63f)
                lineTo(67f, 36f)
            }
            canvas.drawPath(check, iconPaint)
        }
        return bmp
    }

    private fun renderHeatmapBitmap(habit: NativeHabit, weekStartsMon: Boolean): Bitmap {
        val width = 640
        val height = 228
        val weeks = 16
        val rows = 7
        val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)

        val today = HabitNativeStore.today()
        val currentWeekStart = HabitNativeStore.startOfWeek(today, weekStartsMon)
        val gridStart = HabitNativeStore.addDays(currentWeekStart, -(weeks - 1) * 7)

        val gap = 8f
        val availW = width - 16f
        val availH = height - 16f
        val cellSize = min(
            (availW - gap * (weeks - 1)) / weeks,
            (availH - gap * (rows - 1)) / rows
        )
        val totalW = weeks * cellSize + (weeks - 1) * gap
        val totalH = rows * cellSize + (rows - 1) * gap
        val originX = (width - totalW) / 2f
        val originY = (height - totalH) / 2f
        val radius = cellSize * 0.24f

        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.6f
            color = Color.argb(230, 255, 255, 255)
        }
        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = Color.argb(70, 255, 255, 255)
        }

        val emptyColor = Color.argb(26, 255, 255, 255)
        val futureColor = Color.argb(12, 255, 255, 255)
        val slipColor = Color.argb(220, 255, 82, 82)

        for (w in 0 until weeks) {
            val weekStart = HabitNativeStore.addDays(gridStart, w * 7)
            for (d in 0 until rows) {
                val date = HabitNativeStore.addDays(weekStart, d)
                val isFuture = HabitNativeStore.daysBetween(today, date) > 0
                val isToday = HabitNativeStore.daysBetween(date, today) == 0
                val isFreeDay = habit.type != "quit" && !habit.isActiveWeekday(date)
                val isSlip = !isFuture && habit.isSlipOn(date)
                val progress = if (isFuture) 0f else habit.progressForDate(date)

                fillPaint.color = when {
                    isFuture -> futureColor
                    isSlip -> slipColor
                    progress <= 0f -> emptyColor
                    progress < 0.35f -> colorWithAlpha(habit.colorValue, 95)
                    progress < 0.70f -> colorWithAlpha(habit.colorValue, 155)
                    progress < 1.0f -> colorWithAlpha(habit.colorValue, 208)
                    else -> habit.colorValue
                }

                val x0 = originX + w * (cellSize + gap)
                val y0 = originY + d * (cellSize + gap)
                val rect = RectF(x0, y0, x0 + cellSize, y0 + cellSize)
                canvas.drawRoundRect(rect, radius, radius, fillPaint)

                if (isFreeDay && !isFuture && progress <= 0f) {
                    canvas.drawCircle(rect.centerX(), rect.centerY(), cellSize * 0.11f, dotPaint)
                }
                if (isToday) {
                    canvas.drawRoundRect(rect, radius, radius, borderPaint)
                }
            }
        }
        return bmp
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val todayIds = manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))
        for (id in todayIds) updateTodayWidget(context, manager, id)

        val heatmapIds = manager.getAppWidgetIds(ComponentName(context, HeatmapWidgetProvider::class.java))
        for (id in heatmapIds) updateHeatmapWidget(context, manager, id)
    }

    fun updateTodayWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_today)
        val habits = HabitNativeStore.loadActiveHabits(context)
        val today = HabitNativeStore.today()
        val weekMon = HabitNativeStore.weekStartsOnMonday(context)

        views.setOnClickPendingIntent(R.id.today_header_area, openAppIntent(context, 4000))

        val rowIds = intArrayOf(R.id.today_row_0, R.id.today_row_1, R.id.today_row_2, R.id.today_row_3, R.id.today_row_4)
        val badgeIds = intArrayOf(R.id.today_badge_0, R.id.today_badge_1, R.id.today_badge_2, R.id.today_badge_3, R.id.today_badge_4)
        val emojiIds = intArrayOf(R.id.today_emoji_0, R.id.today_emoji_1, R.id.today_emoji_2, R.id.today_emoji_3, R.id.today_emoji_4)
        val nameIds = intArrayOf(R.id.today_name_0, R.id.today_name_1, R.id.today_name_2, R.id.today_name_3, R.id.today_name_4)
        val streakIds = intArrayOf(R.id.today_streak_0, R.id.today_streak_1, R.id.today_streak_2, R.id.today_streak_3, R.id.today_streak_4)
        val checkIds = intArrayOf(R.id.today_check_0, R.id.today_check_1, R.id.today_check_2, R.id.today_check_3, R.id.today_check_4)

        if (habits.isEmpty()) {
            views.setTextViewText(R.id.today_counter, "0 hábitos")
            views.setViewVisibility(R.id.today_empty, View.VISIBLE)
            views.setViewVisibility(R.id.today_next_btn, View.GONE)
            for (r in rowIds) views.setViewVisibility(r, View.GONE)
            views.setOnClickPendingIntent(R.id.today_empty, openAppIntent(context, 4001))
            manager.updateAppWidget(widgetId, views)
            return
        }

        val doneTotal = habits.count { it.isCompletedOn(today) }
        views.setTextViewText(R.id.today_counter, "$doneTotal/${habits.size} listos")
        views.setViewVisibility(R.id.today_empty, View.GONE)

        val totalPages = (habits.size + PAGE_SIZE - 1) / PAGE_SIZE
        val page = HabitNativeStore.getTodayPage(context) % totalPages
        val startIdx = page * PAGE_SIZE

        if (totalPages > 1) {
            views.setViewVisibility(R.id.today_next_btn, View.VISIBLE)
            val nextIntent = Intent(context, TodayWidgetProvider::class.java).apply {
                action = ACTION_TODAY_NEXT_PAGE
                setPackage(context.packageName)
            }
            views.setOnClickPendingIntent(
                R.id.today_next_btn,
                PendingIntent.getBroadcast(context, 4100 + widgetId, nextIntent, immutableFlag())
            )
        } else {
            views.setViewVisibility(R.id.today_next_btn, View.GONE)
        }

        for (slot in 0 until PAGE_SIZE) {
            val habitIdx = startIdx + slot
            if (habitIdx >= habits.size) {
                views.setViewVisibility(rowIds[slot], View.GONE)
                continue
            }
            val habit = habits[habitIdx]
            val done = habit.isCompletedOn(today)
            val slip = habit.isSlipOn(today)
            val streak = HabitNativeStore.computeStreak(habit, weekMon)

            views.setViewVisibility(rowIds[slot], View.VISIBLE)
            views.setImageViewBitmap(badgeIds[slot], renderBadgeBitmap(habit.colorValue))
            views.setTextViewText(emojiIds[slot], habit.emoji)
            views.setTextViewText(nameIds[slot], habit.name)
            views.setTextViewText(
                streakIds[slot],
                if (streak.count > 0) "🔥 ${streak.count}" else ""
            )
            views.setTextColor(streakIds[slot], habit.colorValue)
            views.setImageViewBitmap(checkIds[slot], renderActionButtonBitmap(habit, done, slip))

            views.setOnClickPendingIntent(rowIds[slot], openAppIntent(context, 4200 + slot))
            val toggleIntent = Intent(context, TodayWidgetProvider::class.java).apply {
                action = ACTION_TOGGLE_HABIT
                setPackage(context.packageName)
                putExtra(EXTRA_HABIT_ID, habit.id)
            }
            views.setOnClickPendingIntent(
                checkIds[slot],
                PendingIntent.getBroadcast(
                    context,
                    4300 + widgetId * 10 + slot,
                    toggleIntent,
                    immutableFlag()
                )
            )
        }
        manager.updateAppWidget(widgetId, views)
    }

    fun updateHeatmapWidget(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val views = RemoteViews(context.packageName, R.layout.widget_heatmap)
        val (habit, totalCount) = HabitNativeStore.resolveHeatmapHabit(context)
        val weekMon = HabitNativeStore.weekStartsOnMonday(context)

        views.setOnClickPendingIntent(R.id.hm_header_area, openAppIntent(context, 5000))

        if (habit == null) {
            views.setViewVisibility(R.id.hm_content, View.GONE)
            views.setViewVisibility(R.id.hm_empty, View.VISIBLE)
            views.setOnClickPendingIntent(R.id.hm_empty, openAppIntent(context, 5001))
            manager.updateAppWidget(widgetId, views)
            return
        }

        views.setViewVisibility(R.id.hm_content, View.VISIBLE)
        views.setViewVisibility(R.id.hm_empty, View.GONE)

        val today = HabitNativeStore.today()
        val done = habit.isCompletedOn(today)
        val slip = habit.isSlipOn(today)
        val streak = HabitNativeStore.computeStreak(habit, weekMon)

        views.setImageViewBitmap(R.id.hm_badge, renderBadgeBitmap(habit.colorValue))
        views.setTextViewText(R.id.hm_emoji, habit.emoji)
        views.setTextViewText(R.id.hm_title, habit.name)
        views.setTextViewText(R.id.hm_subtitle, "🔥 ${streak.count} ${streak.unitLabel} · 16 sem.")
        views.setTextColor(R.id.hm_subtitle, habit.colorValue)
        views.setImageViewBitmap(R.id.hm_check_btn, renderActionButtonBitmap(habit, done, slip))
        views.setImageViewBitmap(R.id.hm_grid_img, renderHeatmapBitmap(habit, weekMon))

        val toggleIntent = Intent(context, HeatmapWidgetProvider::class.java).apply {
            action = ACTION_TOGGLE_HABIT
            setPackage(context.packageName)
            putExtra(EXTRA_HABIT_ID, habit.id)
        }
        views.setOnClickPendingIntent(
            R.id.hm_check_btn,
            PendingIntent.getBroadcast(context, 5100 + widgetId, toggleIntent, immutableFlag())
        )

        if (totalCount > 1) {
            views.setViewVisibility(R.id.hm_prev_btn, View.VISIBLE)
            views.setViewVisibility(R.id.hm_next_btn, View.VISIBLE)
            val prevIntent = Intent(context, HeatmapWidgetProvider::class.java).apply {
                action = ACTION_HEATMAP_PREV
                setPackage(context.packageName)
            }
            val nextIntent = Intent(context, HeatmapWidgetProvider::class.java).apply {
                action = ACTION_HEATMAP_NEXT
                setPackage(context.packageName)
            }
            views.setOnClickPendingIntent(
                R.id.hm_prev_btn,
                PendingIntent.getBroadcast(context, 5200 + widgetId, prevIntent, immutableFlag())
            )
            views.setOnClickPendingIntent(
                R.id.hm_next_btn,
                PendingIntent.getBroadcast(context, 5300 + widgetId, nextIntent, immutableFlag())
            )
        } else {
            views.setViewVisibility(R.id.hm_prev_btn, View.GONE)
            views.setViewVisibility(R.id.hm_next_btn, View.GONE)
        }

        manager.updateAppWidget(widgetId, views)
    }
}

class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) WidgetUpdater.updateTodayWidget(context, manager, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            WidgetUpdater.ACTION_TOGGLE_HABIT -> {
                val habitId = intent.getStringExtra(WidgetUpdater.EXTRA_HABIT_ID) ?: return
                HabitNativeStore.quickTapHabitToday(context, habitId)
                WidgetUpdater.refreshAll(context)
            }
            WidgetUpdater.ACTION_TODAY_NEXT_PAGE -> {
                val habits = HabitNativeStore.loadActiveHabits(context)
                val pages = maxOf(1, (habits.size + 4) / 5)
                val next = (HabitNativeStore.getTodayPage(context) + 1) % pages
                HabitNativeStore.setTodayPage(context, next)
                WidgetUpdater.refreshAll(context)
            }
        }
    }
}

class HeatmapWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) WidgetUpdater.updateHeatmapWidget(context, manager, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            WidgetUpdater.ACTION_TOGGLE_HABIT -> {
                val habitId = intent.getStringExtra(WidgetUpdater.EXTRA_HABIT_ID) ?: return
                HabitNativeStore.quickTapHabitToday(context, habitId)
                WidgetUpdater.refreshAll(context)
            }
            WidgetUpdater.ACTION_HEATMAP_PREV -> {
                HabitNativeStore.cycleHeatmapHabit(context, -1)
                WidgetUpdater.refreshAll(context)
            }
            WidgetUpdater.ACTION_HEATMAP_NEXT -> {
                HabitNativeStore.cycleHeatmapHabit(context, 1)
                WidgetUpdater.refreshAll(context)
            }
        }
    }
}

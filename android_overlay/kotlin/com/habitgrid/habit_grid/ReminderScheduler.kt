package com.habitgrid.habit_grid

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import java.util.Calendar
import kotlin.math.abs

object ReminderScheduler {
    const val CHANNEL_ID = "habitgrid_reminders"
    const val ACTION_REMINDER = "com.habitgrid.ACTION_REMINDER"
    const val ACTION_MARK_DONE = "com.habitgrid.ACTION_MARK_DONE"
    const val EXTRA_HABIT_ID = "habit_id"
    const val EXTRA_NOTIF_ID = "notif_id"

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Recordatorios de hábitos",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Avisos locales 100% offline de HabitGrid"
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    fun hasNotificationPermission(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !nm.areNotificationsEnabled()) {
            return false
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun requestCodeForHabit(habitId: String): Int {
        return (abs(habitId.hashCode()) % 100_000) + 1000
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
    }

    fun rescheduleAll(context: Context) {
        ensureChannel(context)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // Cancelar alarmas anteriores
        val oldCodes = HabitNativeStore.getScheduledCodes(context)
        for (code in oldCodes) {
            val cancelIntent = Intent(context, HabitReminderReceiver::class.java).apply {
                action = ACTION_REMINDER
                setPackage(context.packageName)
            }
            val pi = PendingIntent.getBroadcast(context, code, cancelIntent, immutableFlag())
            am.cancel(pi)
        }

        val habits = HabitNativeStore.loadActiveHabits(context)
        val newCodes = mutableSetOf<Int>()
        val now = System.currentTimeMillis()
        val exactAllowed = canScheduleExactAlarms(context)

        for (habit in habits) {
            if (!habit.reminderEnabled || habit.reminderWeekdays.isEmpty()) continue
            val nextTrigger = computeNextTriggerMillis(
                now,
                habit.reminderHour,
                habit.reminderMinute,
                habit.reminderWeekdays
            ) ?: continue

            val code = requestCodeForHabit(habit.id)
            val intent = Intent(context, HabitReminderReceiver::class.java).apply {
                action = ACTION_REMINDER
                setPackage(context.packageName)
                putExtra(EXTRA_HABIT_ID, habit.id)
            }
            val pi = PendingIntent.getBroadcast(context, code, intent, immutableFlag())

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    if (exactAllowed) {
                        am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextTrigger, pi)
                    } else {
                        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextTrigger, pi)
                    }
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, nextTrigger, pi)
                }
                newCodes.add(code)
            } catch (_: SecurityException) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextTrigger, pi)
                    newCodes.add(code)
                }
            }
        }
        HabitNativeStore.saveScheduledCodes(context, newCodes)
    }

    private fun computeNextTriggerMillis(
        nowMillis: Long,
        hour: Int,
        minute: Int,
        weekdays: Set<Int>
    ): Long? {
        for (offset in 0..7) {
            val candidate = Calendar.getInstance().apply {
                timeInMillis = nowMillis
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val iso = HabitNativeStore.isoWeekday(candidate)
            if (weekdays.contains(iso) && candidate.timeInMillis > nowMillis + 1_000L) {
                return candidate.timeInMillis
            }
        }
        return null
    }

    fun showHabitNotification(context: Context, habit: NativeHabit) {
        if (!hasNotificationPermission(context)) return
        ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notifId = requestCodeForHabit(habit.id)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(context, notifId, openIntent, immutableFlag())

        val streak = HabitNativeStore.computeStreak(habit, HabitNativeStore.weekStartsOnMonday(context))
        val bodyText = if (streak.count > 0) {
            "Mantén tu racha de ${streak.count} ${streak.unitLabel}."
        } else {
            "Un cuadro más hoy hace la diferencia."
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_habitgrid)
            .setColor(habit.colorValue)
            .setContentTitle("${habit.emoji} ${habit.name}")
            .setContentText(bodyText)
            .setContentIntent(contentPi)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)

        // Evitar botón rápido en hábitos tipo "quit" para no registrar una recaída por error
        if (habit.type != "quit") {
            val doneIntent = Intent(context, HabitReminderReceiver::class.java).apply {
                action = ACTION_MARK_DONE
                setPackage(context.packageName)
                putExtra(EXTRA_HABIT_ID, habit.id)
                putExtra(EXTRA_NOTIF_ID, notifId)
            }
            val donePi = PendingIntent.getBroadcast(
                context,
                notifId + 200_000,
                doneIntent,
                immutableFlag()
            )
            val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_stat_habitgrid),
                    "Marcar hecho",
                    donePi
                ).build()
            } else {
                @Suppress("DEPRECATION")
                Notification.Action.Builder(
                    R.drawable.ic_stat_habitgrid,
                    "Marcar hecho",
                    donePi
                ).build()
            }
            builder.addAction(action)
        }

        nm.notify(notifId, builder.build())
    }

    fun sendTestNotification(context: Context): Boolean {
        if (!hasNotificationPermission(context)) return false
        ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(context, 9999, openIntent, immutableFlag())

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder
            .setSmallIcon(R.drawable.ic_stat_habitgrid)
            .setColor(0xFF22C55E.toInt())
            .setContentTitle("🔥 HabitGrid activo")
            .setContentText("Tus recordatorios offline funcionan y se reflejan en tu reloj.")
            .setContentIntent(contentPi)
            .setAutoCancel(true)

        nm.notify(9999, builder.build())
        return true
    }
}

class HabitReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val habitId = intent.getStringExtra(ReminderScheduler.EXTRA_HABIT_ID) ?: return
        when (intent.action) {
            ReminderScheduler.ACTION_REMINDER -> {
                val habit = HabitNativeStore.findHabitById(context, habitId)
                if (habit != null && habit.reminderEnabled) {
                    val today = HabitNativeStore.today()
                    val isoToday = HabitNativeStore.isoWeekday(today)
                    if (habit.reminderWeekdays.contains(isoToday) && !habit.isCompletedOn(today)) {
                        ReminderScheduler.showHabitNotification(context, habit)
                    }
                }
                ReminderScheduler.rescheduleAll(context)
            }

            ReminderScheduler.ACTION_MARK_DONE -> {
                HabitNativeStore.markDoneFromNotification(context, habitId)
                val notifId = intent.getIntExtra(ReminderScheduler.EXTRA_NOTIF_ID, 0)
                if (notifId != 0) {
                    val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(notifId)
                }
                WidgetUpdater.refreshAll(context)
            }
        }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> {
                ReminderScheduler.rescheduleAll(context)
                WidgetUpdater.refreshAll(context)
            }
        }
    }
}

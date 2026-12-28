package com.habitgrid.habit_grid

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.habitgrid/native"
    private val reqPostNotifications = 4401
    private var pendingPermResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncNative" -> {
                        val habitsJson = call.argument<String>("habitsJson") ?: "[]"
                        val settingsJson = call.argument<String>("settingsJson") ?: "{}"
                        HabitNativeStore.saveFromFlutter(this, habitsJson, settingsJson)
                        ReminderScheduler.rescheduleAll(this)
                        WidgetUpdater.refreshAll(this)
                        result.success(null)
                    }

                    "consumeWidgetChanges" -> {
                        result.success(HabitNativeStore.consumeDirtyHabitsJson(this))
                    }

                    "setPinnedHabitId" -> {
                        val habitId = call.argument<String>("habitId")
                        HabitNativeStore.setPinnedHabitId(this, habitId)
                        WidgetUpdater.refreshAll(this)
                        result.success(null)
                    }

                    "hasNotificationPermission" -> {
                        result.success(ReminderScheduler.hasNotificationPermission(this))
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                                PackageManager.PERMISSION_GRANTED
                            ) {
                                result.success(true)
                            } else {
                                pendingPermResult?.success(false)
                                pendingPermResult = result
                                requestPermissions(
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    reqPostNotifications
                                )
                            }
                        } else {
                            result.success(ReminderScheduler.hasNotificationPermission(this))
                        }
                    }

                    "sendTestNotification" -> {
                        result.success(ReminderScheduler.sendTestNotification(this))
                    }

                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                            }
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }

                    "canScheduleExactAlarms" -> {
                        result.success(ReminderScheduler.canScheduleExactAlarms(this))
                    }

                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        }
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqPostNotifications) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.habitgrid/native');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> syncNative({
    required String habitsJson,
    required String settingsJson,
  }) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('syncNative', {
        'habitsJson': habitsJson,
        'settingsJson': settingsJson,
      });
    } on MissingPluginException {
      // Safe no-op in tests or non-Android builds
    } on PlatformException {
      // Ignore transient platform channel issues
    }
  }

  static Future<String?> consumeWidgetChanges() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('consumeWidgetChanges');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<void> setPinnedHabitId(String? habitId) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('setPinnedHabitId', {
        'habitId': habitId,
      });
    } on MissingPluginException {
      // No-op
    } on PlatformException {
      // No-op
    }
  }

  static Future<bool> hasNotificationPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasNotificationPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel
              .invokeMethod<bool>('requestNotificationPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> sendTestNotification() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('sendTestNotification') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } on MissingPluginException {
      // No-op
    } on PlatformException {
      // No-op
    }
  }

  static Future<bool> canScheduleExactAlarms() async {
    if (!isSupported) return true;
    try {
      return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ??
          true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  static Future<void> openExactAlarmSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } on MissingPluginException {
      // No-op
    } on PlatformException {
      // No-op
    }
  }
}

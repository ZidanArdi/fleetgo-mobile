import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/fleet_reminder.dart';

abstract interface class LocalNotificationService {
  Future<void> initialize();

  Future<bool> requestPermissions();

  Future<int> syncReminders(List<FleetReminder> reminders, {DateTime? now});

  Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  });
}

class FlutterLocalNotificationService implements LocalNotificationService {
  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
        'fleetgo_reminders',
        'FleetGo Reminders',
        channelDescription: 'Local on-device reminders for service schedules, taxes, SIM expiry, and scheduled trips.',
        importance: Importance.high,
        priority: Priority.high,
      );

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      linux: LinuxInitializationSettings(defaultActionName: 'Open FleetGo'),
      windows: WindowsInitializationSettings(
        appName: 'FleetGo',
        appUserModelId: 'com.zidanardi.fleetgo.desktop',
        guid: '4d9f1a6b-2c4e-4b78-9d2a-91d6f8b3c104',
      ),
    );

    try {
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } on MissingPluginException {
      // Unsupported in pure VM unit tests.
    } on UnimplementedError {
      // Unsupported on current platform.
    }
  }

  @override
  Future<bool> requestPermissions() async {
    await initialize();
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? false;
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } on MissingPluginException {
      return false;
    } on UnimplementedError {
      return false;
    }
  }

  @override
  Future<int> syncReminders(
    List<FleetReminder> reminders, {
    DateTime? now,
  }) async {
    await initialize();
    final refNow = now ?? DateTime.now();

    try {
      await _plugin.cancelAll();
    } on MissingPluginException {
      return 0;
    } on UnimplementedError {
      // Continue safely on platforms without cancelAll implementation.
    }

    var scheduledCount = 0;
    for (final reminder in reminders) {
      final targetTime = reminder.dueAt.isAfter(refNow)
          ? reminder.dueAt
          : refNow.add(Duration(seconds: 5 + scheduledCount * 2));

      try {
        await _plugin.zonedSchedule(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: tz.TZDateTime.from(targetTime, tz.local),
          notificationDetails: _notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: reminder.routePath,
        );
        scheduledCount++;
      } on MissingPluginException {
        return scheduledCount;
      } on UnimplementedError {
        // Fallback: platform does not support zonedSchedule.
      }
    }
    return scheduledCount;
  }

  @override
  Future<void> showImmediateNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _notificationDetails,
        payload: payload,
      );
    } on MissingPluginException {
      // Ignore in headless tests.
    } on UnimplementedError {
      // Ignore on unsupported platforms.
    }
  }
}

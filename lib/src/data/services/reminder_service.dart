import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../domain/models/context_memory.dart';
import '../../logic/reminders.dart';

/// Schedules notifications for memories that have a reminder.
class ReminderService {
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'Dates you asked to be reminded about',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _lastSync = Future.value();
  Future<bool?>? _ready;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Calls [onOpened] with a memory's id when its notification is tapped.
  Future<void> listen(void Function(String memoryId) onOpened) async {
    if (!isSupported) return;
    await _initialize(onOpened);
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final id = launch?.notificationResponse?.payload;
    if ((launch?.didNotificationLaunchApp ?? false) && id != null) onOpened(id);
  }

  Future<void> _initialize([void Function(String memoryId)? onOpened]) => _ready ??= _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          // Permission is asked for when the first reminder is saved.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final id = response.payload;
          if (id != null) onOpened?.call(id);
        },
      );

  /// Asks to show notifications if needed. Returns whether they are allowed.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await _initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Makes the scheduled notifications match [memories]. Calls run one at a
  /// time, so the newest list always wins.
  Future<void> sync(List<ContextMemory> memories) =>
      _lastSync = _lastSync.catchError((Object _) {}).then((_) => _sync(memories));

  Future<void> _sync(List<ContextMemory> memories) async {
    if (!isSupported) return;
    await _initialize();
    final now = DateTime.now();
    final wanted = {
      for (final memory in memories)
        for (final notice in noticesFor(memory, now))
          _idFor('${memory.id}/${notice.daysBefore}/${notice.repeatsYearly}'): (memory, notice),
    };
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!wanted.containsKey(pending.id)) await _plugin.cancel(pending.id);
    }
    // Older Android versions can deliver an inexact alarm that is months away
    // weeks late. Newer ones keep it within the hour but restrict exact alarms.
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final scheduleMode = await android?.canScheduleExactNotifications() ?? false
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    for (final MapEntry(key: id, value: (memory, notice)) in wanted.entries) {
      await _plugin.zonedSchedule(
        id,
        memory.entityName,
        describeNotice(notice),
        // The same moment in UTC. It is worked out again whenever the app opens,
        // which corrects yearly reminders after a move or a clock change.
        tz.TZDateTime.from(notice.at, tz.UTC),
        _details,
        payload: memory.id,
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: notice.repeatsYearly ? DateTimeComponents.dateAndTime : null,
      );
    }
  }

  /// Dart's hashCode can differ between runs, so notification ids use FNV-1a.
  static int _idFor(String key) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(key)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}

/// "Tomorrow, 4 March". Leaves out the saved note, which might be private.
String describeNotice(ReminderNotice notice) {
  final date = DateFormat('d MMMM').format(notice.eventDate);
  return switch (notice.daysBefore) {
    0 => 'Today, $date',
    1 => 'Tomorrow, $date',
    7 => 'In a week, on $date',
    final days => 'In $days days, on $date',
  };
}

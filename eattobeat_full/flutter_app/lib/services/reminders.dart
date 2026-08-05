import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 每日提醒：本地定时通知。开关/时间存在 ReminderPage（SharedPreferences），
/// 这里负责真正调度。固定通知 id=1001，每天到点重复。
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _inited = false;
  static const int _id = 1001;

  static Future<void> init() async {
    if (_inited) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
    } catch (_) {}
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));
    _inited = true;
  }

  /// 申请通知权限（Android 13+ / iOS）。返回是否授予。
  static Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final a = await android?.requestNotificationsPermission();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final i = await ios?.requestPermissions(alert: true, badge: true, sound: true);
    return (a ?? true) || (i ?? false);
  }

  /// 每天 hour:minute 提醒。失败会抛出（便于上层提示真实原因）。
  static Future<void> scheduleDaily(int hour, int minute) async {
    await init();
    await _plugin.cancel(_id);
    // 用"距现在的时长"算目标时刻，避免本地时区未正确设置导致算错时间
    final nowLocal = DateTime.now();
    var target = DateTime(nowLocal.year, nowLocal.month, nowLocal.day, hour, minute);
    if (!target.isAfter(nowLocal)) target = target.add(const Duration(days: 1));
    final when = tz.TZDateTime.now(tz.local).add(target.difference(nowLocal));
    await _plugin.zonedSchedule(
      _id,
      '该记录今天的 5×5×5 了',
      '打开看看今天覆盖了几个防御系统',
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder', '每日提醒',
          channelDescription: '每天提醒记录 5×5×5',
          importance: Importance.max, priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // 每天同一时间重复
    );
  }

  static Future<void> cancel() async {
    await init();
    await _plugin.cancel(_id);
  }

  /// 15 秒后的一次性定时通知（用于测试定时/精确闹钟是否被系统拦截）。
  static Future<void> scheduleTest() async {
    await init();
    final when = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 15));
    await _plugin.zonedSchedule(
      9100, '定时测试', '这是 15 秒后的定时通知', when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder', '每日提醒',
          importance: Importance.max, priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// 立即弹一条通知（用于测试通知通道是否正常）。
  static Future<void> showNow(String title, String body) async {
    await init();
    await _plugin.show(
      9001, title, body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder', '每日提醒',
          channelDescription: '每天提醒记录 5×5×5',
          importance: Importance.max, priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}

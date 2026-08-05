import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../models/models.dart';

/// 饭圈互动通知的前端控制器（单例）。
/// 开屏 / 切到饭圈时刷新未读数（铃铛红点 + 饭圈 Tab 红点监听 unread）。
/// 因为没有后台推送，开屏若有未读评论会触发一次弹窗触达（pendingPopup）。
class NotificationController {
  NotificationController._();
  static final NotificationController instance = NotificationController._();

  /// 未读总数（铃铛角标、饭圈 Tab 红点监听它）。
  final ValueNotifier<int> unread = ValueNotifier<int>(0);

  /// 开屏拉到的「最近未读评论」——由 root_scaffold 消费后弹一次窗，再清空。
  final ValueNotifier<AppNotification?> pendingPopup = ValueNotifier<AppNotification?>(null);

  bool _popupShownThisRun = false;

  /// 刷新未读数。openApp=true 时（开屏/冷启动）额外尝试评论弹窗触达一次。
  Future<void> refresh({bool openApp = false}) async {
    // 游客也可能发过帖收到评论；只在完全无 token 时跳过（此时请求会 401，靠 try 兜底）。
    if (!ApiClient.instance.isLoggedIn && !ApiClient.instance.isGuest) return;
    try {
      unread.value = await ApiClient.instance.notificationUnreadCount();
    } catch (_) {}
    if (openApp && !_popupShownThisRun) {
      try {
        final n = await ApiClient.instance.latestUnreadNotification();
        if (n != null) { _popupShownThisRun = true; pendingPopup.value = n; }
      } catch (_) {}
    }
  }

  /// 全部标为已读（进入消息中心时调用）。
  Future<void> markAllRead() async {
    unread.value = 0;
    try { await ApiClient.instance.markAllNotificationsRead(); } catch (_) {}
  }

  /// 标记单条已读（点开某条通知时），并本地递减未读数。
  Future<void> markRead(int id) async {
    if (unread.value > 0) unread.value = unread.value - 1;
    try { await ApiClient.instance.markNotificationRead(id); } catch (_) {}
  }
}

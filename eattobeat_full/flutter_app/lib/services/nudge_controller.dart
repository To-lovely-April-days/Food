import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import '../models/models.dart';

/// AI 营养顾问 · 实时 nudge 的前端控制器（单例）。
/// 每天最多一条；今日页提示条为主，补全型「刚打完卡」才弹窗；可在「我的」关闭「智能提醒」。
class NudgeController {
  NudgeController._();
  static final NudgeController instance = NudgeController._();

  /// 当天的 nudge（null=无）。今日页提示条、Tab 红点都监听它。
  final ValueNotifier<AppNudge?> current = ValueNotifier<AppNudge?>(null);

  /// 刚 refresh(justLogged:true) 且拿到 popup 型 nudge 时置位；由页面消费后清空。
  final ValueNotifier<AppNudge?> pendingPopup = ValueNotifier<AppNudge?>(null);

  bool enabled = true; // 智能提醒总开关
  static const _kEnabled = 'nudge_enabled';

  Future<void> loadPref() async {
    final sp = await SharedPreferences.getInstance();
    enabled = sp.getBool(_kEnabled) ?? true;
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kEnabled, v);
    if (!v) { current.value = null; pendingPopup.value = null; }
  }

  /// 拉取今天的 nudge。justLogged=刚打完卡（补全型此时才可能弹窗）。
  Future<void> refresh({bool justLogged = false}) async {
    if (!enabled) { current.value = null; return; }
    try {
      final n = await ApiClient.instance.advisorNudge(date: todayStr(), justLogged: justLogged);
      current.value = n;
      if (n != null && n.popup) pendingPopup.value = n;
    } catch (_) {}
  }

  /// 用户点「知道了」→ 当天不再出。
  Future<void> dismiss() async {
    current.value = null;
    pendingPopup.value = null;
    try { await ApiClient.instance.dismissNudge(date: todayStr()); } catch (_) {}
  }
}

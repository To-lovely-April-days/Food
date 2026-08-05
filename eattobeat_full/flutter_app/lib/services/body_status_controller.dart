import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../models/models.dart';
import 'health_service.dart';

/// 身体状态（恢复力）前端控制器（单例）。
/// 流程：读 Health Connect/HealthKit → 上传后端 → 后端算恢复力 → 卡片展示。
class BodyStatusController {
  BodyStatusController._();
  static final BodyStatusController instance = BodyStatusController._();

  final ValueNotifier<BodyStatus?> status = ValueNotifier<BodyStatus?>(null);
  final ValueNotifier<bool> syncing = ValueNotifier<bool>(false);
  final ValueNotifier<bool> connected = ValueNotifier<bool>(false);  // 是否已授权（即使暂无数据）
  bool _syncedThisRun = false;

  /// 只取后端已算好的今日状态（不触发手表读取），并刷新「是否已授权」。
  Future<void> loadCached() async {
    if (!ApiClient.instance.isLoggedIn && !ApiClient.instance.isGuest) return;
    try { connected.value = await HealthService.instance.hasPermission(); } catch (_) {}
    try { status.value = await ApiClient.instance.bodyStatus(date: todayStr()); } catch (_) {}
  }

  /// 开屏静默同步：只有「已授权」时才读手表；未授权绝不弹系统框（避免开屏突然跳系统授权页）。
  Future<void> sync({bool force = false}) async {
    if (_syncedThisRun && !force) { await loadCached(); return; }
    if (!ApiClient.instance.isLoggedIn && !ApiClient.instance.isGuest) return;
    syncing.value = true;
    try {
      final days = await HealthService.instance.readRecent(days: 30, interactive: false);
      if (days.isNotEmpty) {
        status.value = await ApiClient.instance.syncBiometrics(days);
        _syncedThisRun = true;
      } else {
        await loadCached();
      }
    } catch (_) {
      await loadCached();
    } finally {
      syncing.value = false;
    }
  }

  /// 用户点「连接手表」：弹系统授权 → 读取 → 上传。返回是否已授权。
  Future<bool> connect() async {
    syncing.value = true;
    bool granted = false;
    try {
      final days = await HealthService.instance.readRecent(days: 30, interactive: true);
      granted = await HealthService.instance.hasPermission();
      connected.value = granted;  // 即使暂无数据，也记住「已连接」
      if (days.isNotEmpty) {
        status.value = await ApiClient.instance.syncBiometrics(days);
      }
      _syncedThisRun = true;
    } catch (_) {}
    finally { syncing.value = false; }
    return granted;
  }
}

import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../models/models.dart';

/// 身体状态（恢复力）前端控制器（单例）。
///
/// 首发版本不接可穿戴设备：数据来自用户每日答题录入 →
/// 上传后端 → 后端按 Hooper 量表（睡眠质量/疲劳/压力/肌肉酸痛）+ 睡眠时长算恢复力 → 卡片展示。
/// 后端仍保留 /api/biometrics/sync，日后接回手表时前端补上读取即可，不必改算法。
class BodyStatusController {
  BodyStatusController._();
  static final BodyStatusController instance = BodyStatusController._();

  final ValueNotifier<BodyStatus?> status = ValueNotifier<BodyStatus?>(null);
  final ValueNotifier<bool> syncing = ValueNotifier<bool>(false);

  /// 读取后端已算好的今日状态。
  Future<void> loadCached() async {
    if (!ApiClient.instance.isLoggedIn && !ApiClient.instance.isGuest) return;
    try {
      status.value = await ApiClient.instance.bodyStatus(date: todayStr());
    } catch (_) {}
  }

  /// 今日是否已答过题（答过则卡片显示分数，不再显示入口）。
  bool get answeredToday => status.value?.hasData == true;

  /// 提交今日答题；后端立即重算并返回新状态。返回是否成功。
  Future<bool> submitQuiz({
    int? sleepMin,
    required int sleepQuality,
    required int awakenings,
    required int morning,
    required int soreness,
    required int stress,
    required List<String> disturb,
  }) async {
    syncing.value = true;
    try {
      status.value = await ApiClient.instance.submitManualBiometrics(
        date: todayStr(),
        sleepMin: sleepMin,
        sleepQuality: sleepQuality,
        awakenings: awakenings,
        morning: morning,
        soreness: soreness,
        stress: stress,
        disturb: disturb,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      syncing.value = false;
    }
  }
}

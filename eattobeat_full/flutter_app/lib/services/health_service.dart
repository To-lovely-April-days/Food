import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// 读取系统健康聚合层（安卓 Health Connect / iOS HealthKit）里的
/// 睡眠 / 静息心率 / 血氧 / 步数，按「日」聚合成上传给后端的日记录。
///
/// 说明：小米/红米手环的数据经「小米运动健康」写入 Health Connect（安卓）后本插件即可读到；
/// 该文件把所有 health 插件调用集中在这里，且全程 try/catch，读不到就返回空列表，不影响主流程。
/// 真机接入红米 Watch 5 SE 后，字段映射/睡眠分期可能需按实测微调。
class HealthService {
  HealthService._();
  static final HealthService instance = HealthService._();

  final Health _h = Health();
  bool _configured = false;

  static final List<HealthDataType> _types = [
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.STEPS,
  ];
  List<HealthDataAccess> get _read =>
      _types.map((_) => HealthDataAccess.READ).toList();

  /// 只检查是否已授权（不弹系统框）。
  Future<bool> hasPermission() async {
    try {
      if (!_configured) { await _h.configure(); _configured = true; }
      return (await _h.hasPermissions(_types, permissions: _read)) ?? false;
    } catch (e) {
      debugPrint('HealthService.hasPermission: $e');
      return false;
    }
  }

  /// 申请授权（会弹系统 Health Connect / HealthKit 授权页）。失败返回 false。
  Future<bool> ensurePermission() async {
    try {
      if (!_configured) { await _h.configure(); _configured = true; }
      if (await hasPermission()) return true;
      return await _h.requestAuthorization(_types, permissions: _read);
    } catch (e) {
      debugPrint('HealthService.ensurePermission: $e');
      return false;
    }
  }

  /// 读近 [days] 天，按日聚合。
  /// interactive=false（默认）：只在「已授权」时读，绝不弹系统授权框（用于开屏静默同步）。
  /// interactive=true：需要时弹系统授权框（用于用户点「连接」）。
  Future<List<Map<String, dynamic>>> readRecent({int days = 30, bool interactive = false}) async {
    try {
      final ok = interactive ? await ensurePermission() : await hasPermission();
      if (!ok) return [];
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: days));

      List<HealthDataPoint> pts = await _h.getHealthDataFromTypes(
        startTime: start, endTime: now, types: _types);
      pts = _h.removeDuplicates(pts);

      final agg = <String, _Agg>{};
      _Agg of(String d) => agg.putIfAbsent(d, () => _Agg());

      for (final p in pts) {
        final mins = p.dateTo.difference(p.dateFrom).inMinutes.toDouble();
        final num_ = _numVal(p);
        switch (p.type) {
          case HealthDataType.SLEEP_ASLEEP:
            of(_dstr(p.dateTo)).asleep += mins; break;
          case HealthDataType.SLEEP_DEEP:
            final a = of(_dstr(p.dateTo)); a.deep += mins; a.stageSum += mins; break;
          case HealthDataType.SLEEP_REM:
            final a = of(_dstr(p.dateTo)); a.rem += mins; a.stageSum += mins; break;
          case HealthDataType.SLEEP_LIGHT:
            of(_dstr(p.dateTo)).stageSum += mins; break;
          case HealthDataType.RESTING_HEART_RATE:
            if (num_ != null) of(_dstr(p.dateFrom)).rhr.add(num_); break;
          case HealthDataType.HEART_RATE:
            if (num_ != null) of(_dstr(p.dateFrom)).hr.add(num_); break;
          case HealthDataType.BLOOD_OXYGEN:
            if (num_ != null) of(_dstr(p.dateFrom)).spo2.add(num_ <= 1 ? num_ * 100 : num_); break;
          case HealthDataType.STEPS:
            if (num_ != null) of(_dstr(p.dateFrom)).steps += num_; break;
          default: break;
        }
      }

      final out = <Map<String, dynamic>>[];
      agg.forEach((date, a) {
        // 总睡眠：优先用 ASLEEP，否则用分期求和
        final sleep = a.asleep > 0 ? a.asleep : a.stageSum;
        // 静息心率：优先 RESTING_HEART_RATE，否则取当日心率最低约 12% 的均值近似
        int? rhr;
        if (a.rhr.isNotEmpty) {
          rhr = _avg(a.rhr).round();
        } else if (a.hr.length >= 8) {
          final s = [...a.hr]..sort();
          final k = (s.length * 0.12).ceil().clamp(3, s.length);
          rhr = _avg(s.sublist(0, k)).round();
        }
        out.add({
          'date': date,
          if (sleep > 0) 'sleepMin': sleep.round(),
          if (a.deep > 0) 'deepMin': a.deep.round(),
          if (a.rem > 0) 'remMin': a.rem.round(),
          if (rhr != null) 'restingHr': rhr,
          if (a.spo2.isNotEmpty) 'spo2': _avg(a.spo2).round(),
          if (a.steps > 0) 'steps': a.steps.round(),
        });
      });
      // 只保留有实质信号的天
      return out.where((m) => m.length > 1).toList();
    } catch (e) {
      debugPrint('HealthService.readRecent: $e');
      return [];
    }
  }

  double? _numVal(HealthDataPoint p) {
    final v = p.value;
    if (v is NumericHealthValue) return v.numericValue.toDouble();
    return null;
  }

  static String _dstr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static double _avg(List<double> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
}

class _Agg {
  double asleep = 0, deep = 0, rem = 0, stageSum = 0, steps = 0;
  final List<double> rhr = [], hr = [], spo2 = [];
}

import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../i18n/l10n.dart';
import '../../services/body_status_controller.dart';

/// 健康数据授权 · 软引导页（系统授权弹窗前的引导，提高授权率）。
/// 点「连接」→ 唤起系统授权(Health Connect / HealthKit) → 成功态。
class HealthAuthPage extends StatefulWidget {
  const HealthAuthPage({super.key});
  @override
  State<HealthAuthPage> createState() => _HealthAuthPageState();
}

class _HealthAuthPageState extends State<HealthAuthPage> {
  int _stage = 0; // 0 引导 · 1 成功 · 2 未连接
  bool _busy = false;

  bool get _ios => Platform.isIOS;
  String get _source => _ios ? tr('Apple 健康', 'Apple Health') : tr('手表 · Health Connect', 'Watch · Health Connect');

  final _rows = <(_HealthIcon, String, String, String)>[
    (_HealthIcon.sleep, '睡眠分析', 'Sleep', '驱动恢复力、情绪与免疫'),
    (_HealthIcon.heart, '静息心率', 'Resting HR', '驱动恢复力与心脏趋势'),
    (_HealthIcon.spo2, '血氧', 'Blood oxygen', '辅助恢复力评估'),
    (_HealthIcon.steps, '步数与活动', 'Steps & activity', '驱动代谢与活动量'),
  ];

  Future<void> _connect() async {
    setState(() => _busy = true);
    bool ok = false;
    try {
      ok = await BodyStatusController.instance.connect();  // 弹系统授权 → 读取 → 上传
    } catch (_) {}
    if (!mounted) return;
    setState(() { _busy = false; _stage = ok ? 1 : 2; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(children: [
            // 顶栏（返回）
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.carbon)),
            ),
            Expanded(child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 4, 26, 24),
              child: _stage == 1 ? _success() : _priming(),
            )),
            _cta(),
          ]),
        ),
      );

  // ---------- 软引导 ----------
  Widget _priming() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _brand(),
        const SizedBox(height: 20),
        Text(tr('连接你的健康数据\n让预测更准', 'Connect your health data\nfor sharper insights'),
            textAlign: TextAlign.center,
            style: AppText.body(25, color: AppColors.carbon, w: FontWeight.w500).copyWith(height: 1.28)),
        const SizedBox(height: 13),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            tr('食力会读取你 $_source 里的身体数据（含过去 30 天），用来生成身体状态与未来预测。数据越全，预测越准。',
               'FoodPower reads your body data from $_source (incl. the last 30 days) to build your body state and forecast. The more data, the more accurate.'),
            textAlign: TextAlign.center,
            style: AppText.body(13.5, color: AppColors.pewter).copyWith(height: 1.6)),
        ),
        const SizedBox(height: 24),
        for (int i = 0; i < _rows.length; i++) _dataRow(_rows[i], first: i == 0),
        const SizedBox(height: 22),
        _privacy(),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.info_outline, size: 14, color: AppColors.silver),
          const SizedBox(width: 6),
          Flexible(child: Text(
            _ios ? tr('下一步，iOS 会让你逐项确认要开放哪些', 'Next, iOS lets you approve each item')
                 : tr('下一步，系统会让你逐项确认要开放哪些', 'Next, the system lets you approve each item'),
            style: AppText.body(11.5, color: AppColors.silver))),
        ]),
        if (_stage == 2) ...[
          const SizedBox(height: 16),
          _failedNote(),
        ],
      ]);

  // ---------- 成功态 ----------
  Widget _success() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 16),
        Center(child: Container(
          width: 62, height: 62,
          decoration: const BoxDecoration(color: Color(0x1F00B386), shape: BoxShape.circle),
          child: const Icon(Icons.check, size: 30, color: Color(0xFF00B386)))),
        const SizedBox(height: 18),
        Text(tr('已连接 $_source', 'Connected · $_source'),
            textAlign: TextAlign.center,
            style: AppText.body(25, color: AppColors.carbon, w: FontWeight.w500).copyWith(height: 1.28)),
        const SizedBox(height: 13),
        Text(tr('下面这些已经开始为你的预测供数了。', 'These are now feeding your insights.'),
            textAlign: TextAlign.center, style: AppText.body(13.5, color: AppColors.pewter)),
        const SizedBox(height: 24),
        for (int i = 0; i < _rows.length; i++) _dataRow(_rows[i], first: i == 0, granted: true),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.watch_outlined, size: 17, color: AppColors.pewter),
            const SizedBox(width: 10),
            Expanded(child: Text(
              tr('数据由手表采集，戴表睡一晚即可拿到睡眠与静息心率；权限随时可在系统设置里调整。',
                 'Data comes from your watch — wear it overnight to get sleep & resting HR. Adjust anytime in system settings.'),
              style: AppText.body(11.5, color: AppColors.graphite).copyWith(height: 1.6))),
          ]),
        ),
      ]);

  Widget _brand() => Center(child: Container(
        width: 64, height: 64,
        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(18)),
        child: const Icon(Icons.favorite, size: 32, color: Colors.white),
      ));

  Widget _dataRow((_HealthIcon, String, String, String) r, {bool first = false, bool granted = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: first ? Colors.transparent : AppColors.cloud))),
        child: Row(children: [
          Container(width: 36, height: 36,
              decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(10)),
              child: Icon(_iconOf(r.$1), size: 20, color: AppColors.carbon)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(r.$2, r.$3), style: AppText.body(14.5, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(granted ? tr('已授权', 'Granted') : r.$4,
                style: AppText.body(11.5, color: granted ? const Color(0xFF00B386) : AppColors.pewter)),
          ])),
          if (granted) const Icon(Icons.check, size: 20, color: Color(0xFF00B386)),
        ]),
      );

  Widget _privacy() => Container(
        padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_outline, size: 20, color: Color(0xFF00B386)),
          const SizedBox(width: 11),
          Expanded(child: RichText(text: TextSpan(children: [
            TextSpan(text: tr('数据只属于你。', 'Your data is yours. '),
                style: AppText.body(11.5, color: AppColors.graphite, w: FontWeight.w600).copyWith(height: 1.65)),
            TextSpan(text: tr('端到端仅用于生成你的健康分析，随时可断开或删除；绝不用于广告或对外分享。',
                'Used only to generate your analysis; disconnect or delete anytime; never for ads or sharing.'),
                style: AppText.body(11.5, color: AppColors.graphite).copyWith(height: 1.65)),
          ]))),
        ]),
      );

  Widget _failedNote() => Container(
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
        decoration: BoxDecoration(color: const Color(0xFFFBF4EA), borderRadius: BorderRadius.circular(11),
            border: Border.all(color: const Color(0xFFF0E1C8))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline, size: 16, color: Color(0xFFC77D2E)),
          const SizedBox(width: 8),
          Expanded(child: Text(
            _ios ? tr('还没连上。请在系统弹窗里允许读取，或到 设置›隐私›健康›食力 打开。',
                      'Not connected. Allow in the dialog, or Settings › Privacy › Health › FoodPower.')
                 : tr('还没连上。请确认已装 Health Connect，并在「小米运动健康 › Health Connect」开启同步后重试。',
                      'Not connected. Install Health Connect and enable sync in Mi Fitness, then retry.'),
            style: AppText.body(11.5, color: const Color(0xFFC77D2E)).copyWith(height: 1.55))),
        ]),
      );

  Widget _cta() {
    if (_stage == 1) {
      return _bottom(_primaryBtn(tr('开始使用', 'Get started'), () => Navigator.pop(context, true)));
    }
    return _bottom(Column(mainAxisSize: MainAxisSize.min, children: [
      _primaryBtn(
        _busy ? tr('连接中…', 'Connecting…')
              : _stage == 2 ? tr('重试连接', 'Retry')
              : (_ios ? tr('连接 Apple 健康', 'Connect Apple Health') : tr('连接手表数据', 'Connect watch data')),
        _busy ? null : _connect,
        icon: Icons.favorite_border,
      ),
      const SizedBox(height: 6),
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text(tr('以后再说', 'Maybe later'), style: AppText.body(14, color: AppColors.pewter, w: FontWeight.w500))),
    ]));
  }

  Widget _bottom(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(26, 12, 26, 18),
        child: child,
      );

  Widget _primaryBtn(String label, VoidCallback? onTap, {IconData? icon}) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 50, alignment: Alignment.center,
          decoration: BoxDecoration(
              color: onTap == null ? AppColors.accent.withOpacity(.55) : AppColors.accent,
              borderRadius: BorderRadius.circular(AppRadius.r)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null && !_busy) ...[Icon(icon, size: 19, color: Colors.white), const SizedBox(width: 8)],
            if (_busy) const Padding(padding: EdgeInsets.only(right: 8),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
            Text(label, style: AppText.body(15, color: Colors.white, w: FontWeight.w500)),
          ]),
        ),
      );

  IconData _iconOf(_HealthIcon i) {
    switch (i) {
      case _HealthIcon.sleep: return Icons.nightlight_round;
      case _HealthIcon.heart: return Icons.favorite_border;
      case _HealthIcon.spo2:  return Icons.bloodtype_outlined;
      case _HealthIcon.steps: return Icons.directions_walk;
    }
  }
}

enum _HealthIcon { sleep, heart, spo2, steps }
